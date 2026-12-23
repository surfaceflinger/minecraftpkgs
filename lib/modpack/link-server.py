#!/usr/bin/env nix-shell
#!nix-shell -i python3 -p python3
"""Refresh the pack's links in the current server data directory."""

import json
import sys
import tempfile
from pathlib import Path


def install(server: Path, paths: list[str]):
    state = Path(".minecraftpkgs-links.json")
    if state.is_symlink():
        raise ValueError(f"refusing to replace symlink {state}")
    old = {}
    if state.exists():
        record = json.loads(state.read_text())
        for generation in [record, *record.get("previous", [])]:
            root = Path(generation["server"])
            if (
                root.parent != server.parent
                or root.name == ".."
                or not isinstance(generation["links"], list)
            ):
                raise ValueError(f"invalid link record in {state}")
            for name in generation["links"]:
                old.setdefault(Path(name), {})[root / name] = str(root)

    wanted = {Path(name): server / name for name in paths}
    owned = {}
    previous = {}
    for dest in sorted(old.keys() | wanted.keys()):
        if (
            not dest.parts
            or dest.is_absolute()
            or ".." in dest.parts
            or dest.parts[0] == state.name
        ):
            raise ValueError(f"invalid server link: {dest}")
        if any(
            p.is_symlink() or (p.exists() and not p.is_dir())
            for p in reversed(dest.parents)
        ):
            if dest in wanted:
                raise ValueError(
                    f"cannot install {dest}: parents must be local directories"
                )
            continue
        target = dest.readlink() if dest.is_symlink() else None
        if target in old.get(dest, {}):
            owned[dest] = target
            previous.setdefault(old[dest][target], []).append(str(dest))
        elif dest in wanted and (target is not None or dest.exists()):
            if wanted[dest].is_file() and dest.is_file():
                print(f"Keeping existing file: {dest}", file=sys.stderr)
                del wanted[dest]
            else:
                raise ValueError(
                    f"cannot install {dest}: move the existing path aside first"
                )

    current = {"server": str(server), "links": list(map(str, wanted))}

    with tempfile.TemporaryDirectory(dir=".") as directory:
        pending = Path(directory) / state
        # Retain both sets of exact targets until every link has been switched.
        generations = [
            {"server": root, "links": names} for root, names in previous.items()
        ]
        pending.write_text(json.dumps({**current, "previous": generations}))
        pending.replace(state)
        for dest, src in wanted.items():
            if owned.get(dest) == src:
                continue
            if dest in owned:
                with tempfile.TemporaryDirectory(dir=dest.parent) as staging:
                    link = Path(staging) / "link"
                    link.symlink_to(src)
                    link.replace(dest)
            else:
                dest.parent.mkdir(parents=True, exist_ok=True)
                dest.symlink_to(src)
        for dest in owned.keys() - wanted.keys():
            dest.unlink()
        pending.write_text(json.dumps(current))
        pending.replace(state)


if __name__ == "__main__":
    try:
        install(Path(sys.argv[1]), sys.argv[2:])
    except (OSError, ValueError, KeyError, TypeError, AttributeError) as error:
        sys.exit(f"server links: {error}")
