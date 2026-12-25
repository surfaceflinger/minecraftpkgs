#!/usr/bin/env nix-shell
#!nix-shell -i python3 -p python3 coreutils jdk25 patch
"""Plain-English tests for maintenance tools: server link runner, lock script, and update checker."""

import http.client
import io
import json
import runpy
import subprocess
import sys
import tempfile
import unittest
import zipfile
from contextlib import chdir, contextmanager
from pathlib import Path
from unittest.mock import patch

# Support both direct runs from any CWD and Nix sandbox runs where lib/ and scripts/ are symlinked into $PWD.
_candidate_root = Path(__file__).resolve().parent.parent
REPO_ROOT = _candidate_root if (_candidate_root / "lib").is_dir() else Path.cwd()
NORMALIZE_JAR = REPO_ROOT / "lib/helpers/NormalizeJar.java"
MODRINTH_UTILS = REPO_ROOT / "scripts/modrinth-utils.py"

install_links = runpy.run_path(str(REPO_ROOT / "lib/modpack/helpers/link-server.py"))[
    "install"
]
lock_script = runpy.run_path(str(REPO_ROOT / "scripts/lock-mod.py"))
install_lock = lock_script["install_lock"]
update_checker = runpy.run_path(str(REPO_ROOT / "scripts/check-updates.py"))
modrinth_utils = runpy.run_path(str(MODRINTH_UTILS))

SHA256_B = "sha256-sZTAuIAhzBFsIcHcdvScLB/hda9by3TIume527+aSMw="


@contextmanager
def temp_working_directory():
    """Create an empty temp folder and make it the working directory inside a test."""
    with tempfile.TemporaryDirectory() as tmp, chdir(tmp):
        yield Path(tmp)


def lock_json(**artifact_overrides):
    """Build a minimal valid gradle.lock JSON, optionally overriding fields on one jar."""
    artifact = {
        "url": "https://example.org/b.jar",
        "hash": SHA256_B,
        **artifact_overrides,
    }
    return json.dumps({"a:b:1": {"b.jar": artifact}})


def update_status(packaged, upstream, minecraft="26.3", game_versions=None):
    """Compare our packaged version against Modrinth's upstream version, returning a status label."""
    args = [packaged, upstream, minecraft]
    if game_versions is not None:
        args.append(game_versions)
    return update_checker["compare"](*args)


class ServerLinkRunnerTests(unittest.TestCase):
    def test_repurposed_parent_folders_are_respected(self):
        with temp_working_directory():
            server = Path.cwd() / "server"
            install_links(server, ["old/file", "moved/file"])

            # Player repurposes `old/` into a regular file and moves `moved/` to `outside/` (leaving a symlink).
            Path("old").rename("saved")
            Path("old").write_text("mine")
            Path("moved").rename("outside")
            Path("moved").symlink_to("outside")

            # What this checks: Requesting a link under `moved/` (now a symlink pointing outside) raises ValueError.
            # Why it is important: Writing through a user symlink would place pack files into an unrelated directory.
            # What it prevents: Path traversal through user-controlled symlinks during server setup.
            with self.assertRaises(ValueError):
                install_links(server, ["moved/file"])

            install_links(server, ["mods"])

            # What this checks: The new `mods` symlink points at the server's own `mods/` directory.
            # Why it is important: Mods loaded by the server must come from the active pack store path.
            # What it prevents: Server loading stale or wrong mod sets.
            self.assertEqual(Path("mods").readlink(), server / "mods")

            # What this checks: The retired symlink inside `moved/file` still resolves to the server's recorded target.
            # Why it is important: Retired links the runner owns are left intact (or cleaned only via their recorded root)
            # without touching whatever real directory `moved` now points to.
            # What it prevents: Deleting or corrupting files inside the user's moved/relocated folder.
            self.assertEqual(Path("outside/file").readlink(), server / "moved/file")

            # What this checks: The user's regular file at `old` (where a pack link once lived) was never overwritten.
            # Why it is important: Once a user replaces a pack-managed directory with their own file, it belongs to them.
            # What it prevents: The runner clobbering files a user created at old pack paths.
            self.assertEqual(Path("old").read_text(), "mine")

    def test_interrupted_upgrade_can_be_retried(self):
        with temp_working_directory():
            first = Path.cwd() / "first"
            second = Path.cwd() / "second"
            for root in (first, second):
                (root / "mods").mkdir(parents=True)
                (root / "settings").mkdir()
                (root / "settings/example").write_text(root.name)

            pack_files = ["mods", "settings/example"]
            install_links(first, pack_files)

            # Simulate a filesystem error partway through switching from `first` to `second`.
            real_replace = Path.replace

            def fail_on_settings(src, dest):
                if dest == Path("settings/example"):
                    raise PermissionError("simulated read-only directory")
                return real_replace(src, dest)

            # What this checks: An upgrade interrupted halfway leaves the runner's link record intact so rerunning
            # the same command completes the switch cleanly.
            # Why it is important: `server.run` is meant to be rerunnable; interrupted upgrades must be recoverable
            # without manual deletion of `.minecraftpkgs-links.json`.
            # What it prevents: A half-upgraded server getting stuck pointing half to the old version and half to the new one.
            with (
                patch.object(Path, "replace", fail_on_settings),
                self.assertRaises(PermissionError),
            ):
                install_links(second, pack_files)

            # What this checks: Immediately after interruption, `mods` already points to `second` while `settings/example` is still from `first`.
            # Why it is important: A partial upgrade can leave mixed generations on disk, which is why the runner must remember pending state.
            # What it prevents: The runner falsely recording the upgrade as finished when files are half-switched.
            self.assertEqual(Path("mods").readlink(), second / "mods")
            self.assertEqual(Path("settings/example").read_text(), "first")

            install_links(second, pack_files)

            # What this checks: Re-running `install_links(second, ...)` after fixing the filesystem finishes linking both files to `second`.
            # Why it is important: Users recover from interrupted upgrades simply by running the same command again.
            # What it prevents: Failed upgrades permanently wedging a server directory.
            self.assertEqual(Path("mods").readlink(), second / "mods")
            self.assertEqual(Path("settings/example").read_text(), "second")


class LockScriptTests(unittest.TestCase):
    def test_invalid_lockfiles_never_overwrite_existing_lock(self):
        valid = lock_json().encode()
        bad_lockfiles = [
            ("empty file", b""),
            ("empty JSON object", b"{}"),
            ("truncated JSON", b"{"),
            ("artifact missing url and hash", b'{"a:b:1":{"b.jar":{}}}'),
            ("non-sha256 base64 hash", lock_json(hash="sha256-YQ==").encode()),
            ("unavailable placeholder URL", lock_json(url="unavailable").encode()),
            (
                "uppercase HTTPS scheme rejected",
                lock_json(url="HTTPS://example.org/b.jar").encode(),
            ),
            ("extra unexpected fields like size", lock_json(size=2).encode()),
            ("null hash", lock_json(hash=None).encode()),
            ("non-UTF8 (UTF-16) encoding", lock_json().encode("utf-16")),
        ]
        with tempfile.TemporaryDirectory() as tmp:
            source = Path(tmp) / "gradle.lock"
            destination = Path(tmp) / "fabric.lock"
            destination.write_bytes(valid)

            for label, content in bad_lockfiles:
                with self.subTest(case=label):
                    source.write_bytes(content)

                    # What this checks: Broken lockfiles (bad JSON, bad hash, bad URL, wrong fields) are rejected
                    # before touching the existing checked-in lockfile.
                    # Why it is important: Replacing a working lockfile with garbage forces a long re-lock and breaks
                    # offline reproducibility for everyone.
                    # What it prevents: Corrupting a known-good `gradle.lock` on a failed lock run.
                    with self.assertRaises(ValueError):
                        install_lock(source, destination)

                    # What this checks: The pre-existing good lockfile on disk is byte-for-byte unchanged after rejection.
                    # Why it is important: Atomic validation must happen before writing so failures are non-destructive.
                    # What it prevents: Failed lock runs leaving a half-written or truncated `gradle.lock`.
                    self.assertEqual(destination.read_bytes(), valid)

    def test_git_failure_never_overwrites_or_registers_lock(self):
        with tempfile.TemporaryDirectory() as tmp:
            source = Path(tmp) / "gradle.lock"
            source.write_text(lock_json())
            destination = Path(tmp) / "locks/fabric.lock"

            git_fails = (
                patch("subprocess.check_output", return_value=b""),
                patch(
                    "subprocess.run",
                    side_effect=subprocess.CalledProcessError(128, "git"),
                ),
            )

            # What this checks: If `git add` / `git ls-files` fails, install_lock aborts and leaves the destination untouched
            # (both when creating a new lock and when updating an existing one).
            # Why it is important: Nix flakes cannot see untracked files, so a lock file that wasn't registered with git
            # would be invisible to `nix build` later.
            # What it prevents: Half-installed lock files or untracked locks silently breaking flake evaluation.
            with git_fails[0], git_fails[1]:
                with self.assertRaises(subprocess.CalledProcessError):
                    install_lock(source, destination)

                # What this checks: A failed new lock registration leaves no stray lock file behind on disk.
                # Why it is important: Untracked leftover files confuse later runs and aren't visible to Nix flakes.
                # What it prevents: Orphaned `gradle.lock` files from failed runs.
                self.assertEqual(list(destination.parent.iterdir()), [])

                destination.parent.mkdir(parents=True, exist_ok=True)
                destination.write_bytes(b"previous")
                with self.assertRaises(subprocess.CalledProcessError):
                    install_lock(source, destination)

                # What this checks: A failed update over an existing lockfile keeps the previous lock contents intact.
                # Why it is important: Users shouldn't lose their working lock just because `git` hiccupped.
                # What it prevents: Overwriting a known-good lock with an uncommitted/untracked one.
                self.assertEqual(destination.read_bytes(), b"previous")

            with patch("subprocess.check_output", return_value=b"fabric.lock\n"):
                install_lock(source, destination)

            # What this checks: Once git operations succeed, the validated lock replaces the destination atomically.
            # Why it is important: Happy path still works when git is healthy.
            # What it prevents: Over-restrictive checks breaking normal lock updates.
            self.assertEqual(destination.read_bytes(), source.read_bytes())


class UpdateCheckerTests(unittest.TestCase):
    def test_version_comparison_cases(self):
        # Each row: packaged, upstream, expected status.
        cases = [
            ("1.12.10", "1.12.9", "AHEAD"),
            ("1.8.2", "1.8.2+HOTFIX", "UPDATE"),
            ("1.8.2+HOTFIX", "1.8.3", "UPDATE"),
            ("1.8.2-hotfix", "1.8.2", "AHEAD"),
            ("3.1.5+mc26.2", "3.1.6+mc.26.2", "UPDATE"),
            ("1.2.1+mc26.3", "v1.2.1-fabric", "OK"),
            ("1.2-pre", "1.2-beta", "DIFF"),
        ]
        for packaged, upstream, expected in cases:
            with self.subTest(packaged=packaged, upstream=upstream):
                # What this checks: Version comparison handles hotfix labels, Minecraft build suffixes (+mc26.2), and v-prefixes.
                # Why it is important: Modrinth versions use inconsistent naming; naive string comparison flags false updates.
                # What it prevents: False update alarms or missing real hotfix updates.
                self.assertEqual(update_status(packaged, upstream), expected)

        # What this checks: Releases built for older Minecraft versions (like `v0.3.3+26.2-fabric`) still match our version.
        # Why it is important: Many mods release one build for a range of Minecraft versions.
        # What it prevents: Marking cross-Minecraft-version releases as out-of-date.
        self.assertEqual(
            update_status("0.3.3", "v0.3.3+26.2-fabric", "26.3", ["26.2", "26.3"]), "OK"
        )

    def test_truncated_http_response_does_not_abort_other_checks(self):
        truncated_error = http.client.IncompleteRead(b"[")
        valid_release = io.BytesIO(b'[{"version_number":"2","game_versions":["26.3"]}]')

        with (
            patch("sys.argv", ["check-updates.py"]),
            patch(
                "subprocess.check_output",
                side_effect=["linux", '{"fabric":{"one":"1","two":"1"}}'],
            ),
            patch(
                "urllib.request.urlopen",
                side_effect=[truncated_error, truncated_error, valid_release],
            ),
            patch("sys.stdout", new_callable=io.StringIO) as fake_stdout,
        ):
            update_checker["main"]()
            lines = fake_stdout.getvalue().splitlines()[1:]

        # What this checks: A truncated HTTP response on mod #1 prints ERROR for that mod and still checks mod #2.
        # Why it is important: Checking dozens of Modrinth projects over flaky connections shouldn't abort the whole report.
        # What it prevents: One network hiccup hiding every subsequent update check.
        self.assertEqual([row.split()[-1] for row in lines], ["ERROR", "UPDATE"])


class NormalizeJarTests(unittest.TestCase):
    def _write_jar(self, path: Path, entries: list[tuple[str, bytes, tuple]]) -> None:
        with zipfile.ZipFile(path, "w") as archive:
            for name, content, date_time in entries:
                info = zipfile.ZipInfo(name, date_time=date_time)
                archive.writestr(info, content)

    def test_normalizes_manifest_order_timestamps_and_nested_metadata(self):
        with tempfile.TemporaryDirectory() as tmp:
            jar_path = Path(tmp) / "mod.jar"
            nested_buf = io.BytesIO()
            with zipfile.ZipFile(nested_buf, "w") as nested:
                meta_info = zipfile.ZipInfo(
                    "META-INF/architectury-loom-nesting-metadata.json",
                    date_time=(2026, 6, 15, 12, 30, 0),
                )
                nested.writestr(meta_info, b'{"nested":true}')
            manifest = (
                b"Manifest-Version: 1.0\r\n"
                b"Implementation-Title: Example\r\n"
                b"Implementation-Timestamp: 2026-06-15T12:30:00Z\r\n"
                b"Timestampe: 2026-06-15\r\n\r\n"
            )
            self._write_jar(
                jar_path,
                [
                    ("z.txt", b"last", (2026, 6, 15, 12, 30, 0)),
                    ("a.txt", b"first", (2025, 1, 2, 3, 4, 0)),
                    ("META-INF/MANIFEST.MF", manifest, (2026, 6, 15, 12, 30, 0)),
                    (
                        "META-INF/jars/inner.jar",
                        nested_buf.getvalue(),
                        (2026, 6, 15, 12, 30, 0),
                    ),
                ],
            )

            subprocess.run(
                ["java", "-Duser.timezone=UTC", str(NORMALIZE_JAR), str(jar_path)],
                check=True,
                capture_output=True,
                text=True,
            )

            with zipfile.ZipFile(jar_path) as archive:
                # What this checks: MANIFEST.MF is placed first, remaining entries are sorted lexicographically,
                # and every entry timestamp is pinned to 1980-02-01 00:00:00.
                # Why it is important: Reproducible Nix builds require byte-identical jars regardless of build time.
                # What it prevents: Timestamp or entry-order nondeterminism breaking jar reproducibility.
                self.assertEqual(
                    archive.namelist(),
                    [
                        "META-INF/MANIFEST.MF",
                        "META-INF/jars/inner.jar",
                        "a.txt",
                        "z.txt",
                    ],
                )
                for info in archive.infolist():
                    self.assertEqual(info.date_time, (1980, 2, 1, 0, 0, 0))

                manifest_text = archive.read("META-INF/MANIFEST.MF").decode()
                self.assertIn("Implementation-Title: Example", manifest_text)
                self.assertNotIn("Implementation-Timestamp", manifest_text)
                self.assertNotIn("Timestampe", manifest_text)

                with zipfile.ZipFile(
                    io.BytesIO(archive.read("META-INF/jars/inner.jar"))
                ) as inner:
                    meta_info = inner.getinfo(
                        "META-INF/architectury-loom-nesting-metadata.json"
                    )
                    self.assertEqual(meta_info.date_time, (1980, 2, 1, 0, 0, 0))

    def test_refuses_to_rewrite_signed_jar(self):
        with tempfile.TemporaryDirectory() as tmp:
            jar_path = Path(tmp) / "signed.jar"
            self._write_jar(
                jar_path,
                [
                    (
                        "META-INF/MANIFEST.MF",
                        b"Manifest-Version: 1.0\r\n\r\n",
                        (2026, 1, 1, 0, 0, 0),
                    ),
                    (
                        "META-INF/SIGNER.SF",
                        b"Signature-Version: 1.0\r\n",
                        (2026, 1, 1, 0, 0, 0),
                    ),
                ],
            )
            before = jar_path.read_bytes()

            result = subprocess.run(
                ["java", "-Duser.timezone=UTC", str(NORMALIZE_JAR), str(jar_path)],
                check=False,
                capture_output=True,
                text=True,
            )

            # What this checks: Signed jars (containing META-INF/*.SF) are rejected and left untouched on disk.
            # Why it is important: Rewriting a signed jar invalidates its cryptographic signature.
            # What it prevents: Silently corrupting signed upstream jars during normalization.
            self.assertNotEqual(result.returncode, 0)
            self.assertIn("Refusing to rewrite signed jar", result.stderr)
            self.assertEqual(jar_path.read_bytes(), before)


class ModrinthUtilsTests(unittest.TestCase):
    def test_help_and_unknown_commands(self):
        for args in (["--help"], ["help"]):
            with self.subTest(args=args):
                help_result = subprocess.run(
                    [sys.executable, str(MODRINTH_UTILS), *args],
                    check=False,
                    capture_output=True,
                    text=True,
                )
                self.assertEqual(help_result.returncode, 0)
                self.assertIn("modrinth-utils.py", help_result.stdout)

        for args in ([], ["unknown-command"]):
            with self.subTest(args=args):
                result = subprocess.run(
                    [sys.executable, str(MODRINTH_UTILS), *args],
                    check=False,
                    capture_output=True,
                    text=True,
                )
                self.assertEqual(result.returncode, 2)

    def test_parses_valid_modrinth_urls(self):
        valid_urls = [
            ("https://modrinth.com/mod/sodium", "sodium"),
            (
                "https://www.modrinth.com/datapack/continents/versions?l=fabric#top",
                "continents",
            ),
            ("http://modrinth.com/resourcepack/mod-menu_helper", "mod-menu_helper"),
        ]
        for url, expected_slug in valid_urls:
            with self.subTest(url=url):
                self.assertEqual(
                    modrinth_utils["parse_modrinth_url"](url), expected_slug
                )

    def test_rejects_invalid_modrinth_urls(self):
        bad_urls = [
            "https://example.com/mod/sodium",
            "https://modrinth.com/user/jellysquid3",
            "https://modrinth.com/mod/bad$slug",
            "modrinth.com/mod/sodium",
            "https://modrinth.com/mod/",
        ]
        for url in bad_urls:
            with self.subTest(url=url):
                result = subprocess.run(
                    [sys.executable, str(MODRINTH_UTILS), "url", url],
                    check=False,
                    capture_output=True,
                    text=True,
                )
                self.assertEqual(result.returncode, 2)
                self.assertIn("Not a Modrinth project URL", result.stderr)


if __name__ == "__main__":
    unittest.main()
