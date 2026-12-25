#!/usr/bin/env nix-shell
#!nix-shell -i python3 -p python3
"""Behavioral tests for server.run (link runner) and lib/modpack/helpers/smoke-test.py.

Usage: python3 tests/test_server.py <path-to-server.run> <path-to-lib/modpack/helpers/smoke-test.py>
"""

import os
import subprocess
import sys
import tempfile
from pathlib import Path


def run_smoke_test(smoke_script, cwd, workdir, log_out):
    """Run smoke-test.py in isolated Python mode with `--runner true` (no real server)."""
    return subprocess.run(
        [
            sys.executable,
            "-I",
            smoke_script,
            "--runner",
            "true",
            "--workdir",
            workdir,
            "--log-out",
            log_out,
        ],
        cwd=cwd,
        check=False,
    )


def test_server_runner_paths(runner):
    """
    Exercise server.run path resolution and symlinking without starting a JVM.
    `JAVA_OPTS=-version` makes Java exit 0 immediately if Java is invoked; `runner true` isn't used
    by server.run itself, so server.run calls Java which prints its version and exits cleanly.
    """
    with tempfile.TemporaryDirectory() as tmp:
        root = Path(tmp)
        (root / "other/server").mkdir(parents=True)
        (root / "real/child").mkdir(parents=True)
        (root / "link").symlink_to("real/child")

        # CDPATH points somewhere misleading on purpose: a correct runner must ignore CDPATH and use ./server.
        env = dict(os.environ, JAVA_OPTS="-version", CDPATH=str(root / "other"))
        for given_dir, expected_dir in [
            ("server", "server"),
            ("link/../server", "real/server"),
        ]:
            subprocess.run([runner, given_dir], cwd=root, env=env, check=True)
            # What this checks: `link/../server` resolves to `real/server` (matching real physical path traversal),
            # not `./server` via symlink path text, and CDPATH cannot redirect it into `other/server`.
            # Why it is important: Shell path tricks (`link/../x`) resolve differently depending on physical vs
            # logical traversal; linking into the wrong directory corrupts user files.
            # What it prevents: Server files being linked into an unintended folder.
            assert (root / expected_dir / "mods").is_symlink(), (
                f"missing mods link in {expected_dir}"
            )


def test_smoke_test_refuses_unsafe_paths(smoke_script):
    with tempfile.TemporaryDirectory() as tmp:
        root = Path(tmp)
        work = root / "existing"
        work.mkdir()
        properties = work / "server.properties"
        properties.write_text("online-mode=true\n")
        target = root / "local"
        target.write_text("mine")
        (work / "eula.txt").symlink_to(target)
        (root / "existing.log").symlink_to(target)

        # Case 1: workdir already exists.
        existing_dir_result = run_smoke_test(smoke_script, root, "existing", "new.log")
        # Case 2: log-out path is an existing symlink pointing to someone's local file.
        existing_log_result = run_smoke_test(smoke_script, root, "new", "existing.log")

        # What this checks: smoke-test.py exits 1 when given a work directory that already exists.
        # Why it is important: Reusing a directory could overwrite or read stale state from a real server folder.
        # What it prevents: Smoke tests touching existing server working directories.
        assert existing_dir_result.returncode == 1, (
            "expected failure on existing workdir"
        )

        # What this checks: smoke-test.py exits 1 when `--log-out` points to an existing file (including a symlink).
        # Why it is important: Log output is created exclusively so it never overwrites pre-existing files.
        # What it prevents: Log redirection clobbering an existing file via a symlink.
        assert existing_log_result.returncode == 1, (
            "expected failure on existing log symlink"
        )

        # What this checks: Neither rejected run modified the pre-existing `server.properties` inside the existing workdir.
        # Why it is important: Refusal must happen before writing any files, not halfway through setup.
        # What it prevents: Partial writes corrupting an existing server directory even though the test "failed safely".
        assert properties.read_text() == "online-mode=true\n", (
            "existing server.properties was modified"
        )

        # What this checks: Neither rejected run followed symlinks to overwrite the target file `local`.
        # Why it is important: `eula.txt` and `existing.log` symlinks point to a sentinel file representing user data.
        # What it prevents: Symlink-following writes overwriting user files outside the sandbox.
        assert target.read_text() == "mine", "symlink target was overwritten"


if __name__ == "__main__":
    test_server_runner_paths(Path(sys.argv[1]).resolve())
    test_smoke_test_refuses_unsafe_paths(Path(sys.argv[2]).resolve())
