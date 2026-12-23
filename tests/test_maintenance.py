#!/usr/bin/env nix-shell
#!nix-shell -i python3 -p python3 bash coreutils patch

import http.client
import io
import json
import runpy
import subprocess
import tempfile
import unittest
from contextlib import chdir
from pathlib import Path
from unittest.mock import patch

install_links = runpy.run_path("lib/modpack/link-server.py")["install"]
lock_mod = runpy.run_path("scripts/lock-mod.sh")
install_lock = lock_mod["install_lock"]
updates = runpy.run_path("scripts/check-updates.sh")


def lock_data(**changes):
    artifact = {
        "url": "https://example.org/b.jar",
        "hash": "sha256-sZTAuIAhzBFsIcHcdvScLB/hda9by3TIume527+aSMw=",
        **changes,
    }
    return json.dumps({"a:b:1": {"b.jar": artifact}})


class Maintenance(unittest.TestCase):
    def test_repurposed_config_parent(self):
        with tempfile.TemporaryDirectory() as tmp, chdir(tmp):
            server = Path.cwd() / "server"
            paths = ["old/file", "moved/file"]
            install_links(server, paths)
            Path("old").rename("saved")
            Path("old").write_text("mine")
            Path("moved").rename("outside")
            Path("moved").symlink_to("outside")
            with self.assertRaises(ValueError):
                install_links(server, ["moved/file"])
            install_links(server, ["mods"])
            self.assertEqual(Path("mods").readlink(), server / "mods")
            self.assertEqual(Path("outside/file").readlink(), server / "moved/file")
            self.assertEqual(Path("old").read_text(), "mine")

    def test_retry_interrupted_upgrade(self):
        with tempfile.TemporaryDirectory() as tmp, chdir(tmp):
            first = Path.cwd() / "first"
            second = Path.cwd() / "second"
            for root in (first, second):
                (root / "mods").mkdir(parents=True)
                (root / "settings").mkdir()
                (root / "settings/example").write_text(root.name)
            paths = ["mods", "settings/example"]
            install_links(first, paths)
            replace = Path.replace

            def interrupt(src, dest):
                if dest == Path("settings/example"):
                    raise PermissionError("read-only directory")
                return replace(src, dest)

            with (
                patch.object(Path, "replace", interrupt),
                self.assertRaises(PermissionError),
            ):
                install_links(second, paths)
            self.assertEqual(Path("mods").readlink(), second / "mods")
            self.assertEqual(Path("settings/example").read_text(), "first")
            install_links(second, paths)
            self.assertEqual(Path("settings/example").read_text(), "second")
            self.assertEqual(Path("mods").readlink(), second / "mods")

    def test_lock_patch_only_applies_forward(self):
        with tempfile.TemporaryDirectory() as tmp:
            src = Path(tmp) / "src"
            src.mkdir()
            (src / "file").write_text("old\n")
            diff = Path(tmp) / "change.patch"
            diff.write_text("--- a/file\n+++ b/file\n@@ -1 +1 @@\n-old\n+new\n")
            work = Path(tmp) / "work"
            spec = {"src": src, "patches": [diff], "postPatch": ""}
            lock_mod["prepare_source"](spec, work)
            self.assertEqual((work / "file").read_text(), "new\n")
            spec["patches"] = [diff, diff]
            with self.assertRaises(subprocess.CalledProcessError):
                lock_mod["prepare_source"](spec, Path(tmp) / "retry")

    def test_invalid_lock_preserves_destination(self):
        with tempfile.TemporaryDirectory() as tmp:
            source = Path(tmp) / "gradle.lock"
            dest = Path(tmp) / "fabric.lock"
            dest.write_text(lock_data())
            for data in (
                b"",
                b"{}",
                b"{",
                b'{"a:b:1":{"b.jar":{}}}',
                lock_data(hash="sha256-YQ==").encode(),
                lock_data(url="unavailable").encode(),
                lock_data(url="HTTPS://example.org/b.jar").encode(),
                lock_data(size=2).encode(),
                lock_data(hash=None).encode(),
                lock_data().encode("utf-16"),
            ):
                with self.subTest(data=data):
                    source.write_bytes(data)
                    with self.assertRaises(ValueError):
                        install_lock(source, dest)
                    self.assertEqual(dest.read_bytes(), lock_data().encode())

    def test_git_failure_preserves_locks(self):
        with tempfile.TemporaryDirectory() as tmp:
            source = Path(tmp) / "gradle.lock"
            source.write_text(lock_data())
            dest = Path(tmp) / "locks/fabric.lock"
            with (
                patch("subprocess.check_output", return_value=b""),
                patch(
                    "subprocess.run",
                    side_effect=subprocess.CalledProcessError(128, "git"),
                ),
            ):
                with self.assertRaises(subprocess.CalledProcessError):
                    install_lock(source, dest)
                self.assertEqual(list(dest.parent.iterdir()), [])
                dest.write_bytes(b"previous")
                with self.assertRaises(subprocess.CalledProcessError):
                    install_lock(source, dest)
                self.assertEqual(dest.read_bytes(), b"previous")
            with patch("subprocess.check_output", return_value=b"fabric.lock\n"):
                install_lock(source, dest)
            self.assertEqual(dest.read_bytes(), source.read_bytes())

    def test_updates(self):
        compare = updates["compare"]
        self.assertEqual(compare("1.12.10", "1.12.9", "26.3"), "AHEAD")
        self.assertEqual(compare("1.8.2", "1.8.2+HOTFIX", "26.3"), "UPDATE")
        self.assertEqual(compare("1.8.2+HOTFIX", "1.8.3", "26.3"), "UPDATE")
        self.assertEqual(compare("1.8.2-hotfix", "1.8.2", "26.3"), "AHEAD")
        self.assertEqual(compare("3.1.5+mc26.2", "3.1.6+mc.26.2", "26.3"), "UPDATE")
        self.assertEqual(compare("1.2.1+mc26.3", "v1.2.1-fabric", "26.3"), "OK")
        self.assertEqual(
            compare("0.3.3", "v0.3.3+26.2-fabric", "26.3", ["26.2", "26.3"]), "OK"
        )
        self.assertEqual(compare("1.2-pre", "1.2-beta", "26.3"), "DIFF")
        self.assertEqual(updates["LOADERS"]["ploceus"], "ornithe")

    def test_truncated_release_list(self):
        truncated = http.client.IncompleteRead(b"[")
        releases = io.BytesIO(b'[{"version_number":"2","game_versions":["26.3"]}]')
        with (
            patch("sys.argv", ["check-updates.sh"]),
            patch(
                "subprocess.check_output",
                side_effect=["linux", '{"fabric":{"one":"1","two":"1"}}'],
            ),
            patch(
                "urllib.request.urlopen", side_effect=[truncated, truncated, releases]
            ),
            patch("sys.stdout", new_callable=io.StringIO) as output,
        ):
            updates["main"]()
        self.assertEqual(
            [row.split()[-1] for row in output.getvalue().splitlines()[1:]],
            ["ERROR", "UPDATE"],
        )


if __name__ == "__main__":
    unittest.main()
