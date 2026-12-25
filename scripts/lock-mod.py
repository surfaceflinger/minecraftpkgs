#!/usr/bin/env nix-shell
#!nix-shell -i python3 -p python3 bash nix coreutils findutils gnused git patch
"""Generate and atomically install a mod's gradle.lock."""

import argparse
import base64
import json
import os
import shutil
import subprocess
import tempfile
from pathlib import Path
from urllib.parse import urlsplit


def prepare_source(spec: dict, work: Path) -> None:
    shutil.copytree(spec["src"], work, symlinks=True)
    subprocess.run(["chmod", "-R", "u+w", work], check=True)
    for patch in spec["patches"]:
        subprocess.run(["patch", "--forward", "-p1", "-i", patch], cwd=work, check=True)
    subprocess.run(
        ["bash", "-euo", "pipefail", "-c", spec["postPatch"]], cwd=work, check=True
    )


def validate_lock_data(data: bytes) -> None:
    """Validate gradle.lock structure, URLs, and SHA-256 digests before touching any checked-in lock."""
    lock = json.loads(data.decode("utf-8"))
    if not isinstance(lock, dict) or not lock:
        raise ValueError("empty or invalid Gradle lock")

    for coord, files in lock.items():
        parts = coord.split(":")
        if len(parts) != 3 or not all(parts):
            raise ValueError(f"invalid artifact coordinate: {coord}")
        if not isinstance(files, dict) or not files:
            raise ValueError(f"no artifacts for {coord}")

        for name, artifact in files.items():
            if (
                Path(name).name != name
                or name in ("", "..")
                or not isinstance(artifact, dict)
                or artifact.keys() != {"url", "hash"}
                or not all(isinstance(value, str) for value in artifact.values())
            ):
                raise ValueError(f"invalid artifact {coord}/{name}")

            url = artifact["url"]
            if (
                not url.startswith(("https://", "http://"))
                or not urlsplit(url).hostname
            ):
                raise ValueError(f"invalid URL for {coord}/{name}")

            algorithm, _, digest = artifact["hash"].partition("-")
            if (
                algorithm != "sha256"
                or len(base64.b64decode(digest, validate=True)) != 32
            ):
                raise ValueError(f"invalid SHA-256 for {coord}/{name}")


def install_lock(source: Path, destination: Path) -> None:
    data = source.read_bytes()
    validate_lock_data(data)

    destination.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(dir=destination.parent) as tmp:
        pending = Path(tmp) / destination.name
        pending.write_bytes(data)
        git = ["git", "-C", destination.parent]
        tracked = subprocess.check_output([*git, "ls-files", "--", destination.name])
        add = [*git, "add", "-N", "--", destination.name]

        # Git needs a file for intent-to-add; keep an existing lock in place until Git succeeds.
        if not tracked and not os.path.lexists(destination):
            destination.hardlink_to(pending)
            try:
                subprocess.run(add, check=True)
            except (OSError, subprocess.CalledProcessError):
                destination.unlink()
                raise
            return

        if not tracked:
            subprocess.run(add, check=True)
        pending.replace(destination)


def prepare_clean_gradle_home(tmp: Path) -> Path:
    """Create an isolated Gradle home that still reuses downloaded wrapper distributions."""
    home = tmp / "gradle"
    (home / "wrapper").mkdir(parents=True)
    dists = Path.home() / ".gradle/wrapper/dists"
    if dists.is_dir():
        (home / "wrapper/dists").symlink_to(dists)
    return home


def main() -> None:
    parser = argparse.ArgumentParser(description="Generate a mod's Gradle lock")
    parser.add_argument("mod")
    parser.add_argument("mc")
    parser.add_argument("loader")
    parser.add_argument("--gradle-wrapper", help="override the recipe's Gradle version")
    parser.add_argument("--clean-home", action="store_true")
    args = parser.parse_args()

    repo = Path(__file__).resolve().parent.parent
    build = ["nix", "build", "--impure", "--no-link", "--print-out-paths"]
    attr = f'{repo}#"{args.mc}".{args.loader}.{args.mod}.lockInfo'
    info = Path(subprocess.check_output([*build, attr], text=True).strip())
    spec = json.loads(info.read_text())

    cache = (
        Path(os.environ.get("XDG_CACHE_HOME") or Path.home() / ".cache")
        / "minecraftpkgs-lock"
    )
    cache.mkdir(parents=True, exist_ok=True)

    with tempfile.TemporaryDirectory(dir=cache) as tmp:
        tmp_dir = Path(tmp)
        work = tmp_dir / "src"
        prepare_source(spec, work)
        env = dict(os.environ, JAVA_HOME=spec["toolJdk"])
        if args.clean_home:
            env["GRADLE_USER_HOME"] = str(prepare_clean_gradle_home(tmp_dir))

        wrapper = args.gradle_wrapper or spec["wrapper"]
        cmd = [
            spec["tool"],
            "--gradle-wrapper",
            wrapper,
            "--gradle-jdk",
            spec["buildJdk"],
            "--out-dir",
            tmp,
        ]
        for task in spec["tasks"]:
            cmd.extend(["-t", task])
        cmd.extend(["--", "-Djava.net.preferIPv4Stack=true", *spec["flags"]])

        destination = repo / spec["destination"]
        print(
            f"Locking {destination.relative_to(repo)} with Gradle {wrapper}", flush=True
        )
        subprocess.run(cmd, cwd=work, env=env, check=True)
        install_lock(tmp_dir / "gradle.lock", destination)
    print(f"Updated {destination}")


if __name__ == "__main__":
    try:
        main()
    except (ValueError, OSError, subprocess.CalledProcessError) as error:
        raise SystemExit(str(error)) from error
