#!/usr/bin/env nix-shell
#!nix-shell -i python3 -p python3

import os
import subprocess
import sys
import tempfile
from pathlib import Path


def check_runner(runner, root):
    (root / "other/server").mkdir(parents=True)
    (root / "real/child").mkdir(parents=True)
    (root / "link").symlink_to("real/child")
    env = dict(os.environ, JAVA_OPTS="-version", CDPATH=str(root / "other"))
    for directory, expected in [
        ("server", "server"),
        ("link/../server", "real/server"),
    ]:
        subprocess.run([runner, directory], cwd=root, env=env, check=True)
        assert (root / expected / "mods").is_symlink()


def check_smoke(smoke, root):
    work = root / "existing"
    work.mkdir()
    properties = work / "server.properties"
    properties.write_text("online-mode=true\n")
    target = root / "local"
    target.write_text("mine")
    (work / "eula.txt").symlink_to(target)
    (root / "existing.log").symlink_to(target)
    command = [sys.executable, "-I", smoke, "--runner", "true"]
    for directory, log in [("existing", "new.log"), ("new", "existing.log")]:
        result = subprocess.run(
            [*command, "--workdir", directory, "--log-out", log], cwd=root
        )
        assert result.returncode == 1
        assert properties.read_text() == "online-mode=true\n"
        assert target.read_text() == "mine"


if __name__ == "__main__":
    with tempfile.TemporaryDirectory() as tmp:
        check_runner(Path(sys.argv[1]).resolve(), Path(tmp))
        check_smoke(Path(sys.argv[2]).resolve(), Path(tmp))
