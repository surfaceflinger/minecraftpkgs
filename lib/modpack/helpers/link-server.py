#!/usr/bin/env nix-shell
#!nix-shell -i python3 -p python3
"""Refresh the pack's symlinks in the current server data directory safely across upgrades."""

import json
import sys
import tempfile
from pathlib import Path

STATE_FILE = Path(".minecraftpkgs-links.json")


def load_recorded_links(state: Path, server: Path) -> dict[Path, dict[Path, str]]:
    """Load previously managed symlink targets across active and pending upgrade generations."""
    if state.is_symlink():
        raise ValueError(f"refusing to replace symlink {state}")
    if not state.exists():
        return {}

    recorded: dict[Path, dict[Path, str]] = {}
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
            recorded.setdefault(Path(name), {})[root / name] = str(root)
    return recorded


def has_unmanaged_parent(dest: Path) -> bool:
    """Return True if any parent directory was replaced with a symlink or regular file."""
    return any(
        parent.is_symlink() or (parent.exists() and not parent.is_dir())
        for parent in reversed(dest.parents)
    )


def plan_link_changes(
    state: Path,
    server: Path,
    paths: list[str],
    recorded: dict[Path, dict[Path, str]],
) -> tuple[dict[Path, Path], dict[Path, Path], dict[str, list[str]]]:
    """Validate target paths, detect pack-owned links, and preserve user-owned files."""
    wanted = {Path(name): server / name for name in paths}
    owned: dict[Path, Path] = {}
    previous: dict[str, list[str]] = {}

    for dest in sorted(recorded.keys() | wanted.keys()):
        if (
            not dest.parts
            or dest.is_absolute()
            or ".." in dest.parts
            or dest.parts[0] == state.name
        ):
            raise ValueError(f"invalid server link: {dest}")

        if has_unmanaged_parent(dest):
            if dest in wanted:
                raise ValueError(
                    f"cannot install {dest}: parents must be local directories"
                )
            continue

        target = dest.readlink() if dest.is_symlink() else None
        if target in recorded.get(dest, {}):
            owned[dest] = target
            previous.setdefault(recorded[dest][target], []).append(str(dest))
        elif dest in wanted and (target is not None or dest.exists()):
            if wanted[dest].is_file() and dest.is_file():
                print(f"Keeping existing file: {dest}", file=sys.stderr)
                del wanted[dest]
            else:
                raise ValueError(
                    f"cannot install {dest}: move the existing path aside first"
                )

    return wanted, owned, previous


def apply_link_changes(
    state: Path,
    server: Path,
    wanted: dict[Path, Path],
    owned: dict[Path, Path],
    previous: dict[str, list[str]],
) -> None:
    """Apply symlink updates using a two-phase state record so interrupted upgrades can retry."""
    current = {"server": str(server), "links": list(map(str, wanted))}
    generations = [{"server": root, "links": names} for root, names in previous.items()]

    with tempfile.TemporaryDirectory(dir=".") as directory:
        pending = Path(directory) / state
        # Persist both generations before mutating links so a failed mid-upgrade run can recover.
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


def install(server: Path, paths: list[str]) -> None:
    state = STATE_FILE
    recorded = load_recorded_links(state, server)
    wanted, owned, previous = plan_link_changes(state, server, paths, recorded)
    apply_link_changes(state, server, wanted, owned, previous)


if __name__ == "__main__":
    try:
        install(Path(sys.argv[1]), sys.argv[2:])
    except (OSError, ValueError, KeyError, TypeError, AttributeError) as error:
        sys.exit(f"server links: {error}")
