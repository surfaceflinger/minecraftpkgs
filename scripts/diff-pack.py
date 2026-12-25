#!/usr/bin/env nix-shell
#!nix-shell -i python3 -p python3 nix
"""Compare two modpack manifest.json files or flake installables (.manifest)."""

import argparse
import json
import subprocess
from pathlib import Path


def load_manifest(arg: str) -> dict:
    path = Path(arg)
    if path.is_file():
        return json.loads(path.read_text())
    ref = arg if arg.endswith(".manifest") else f"{arg}.manifest"
    out = subprocess.check_output(
        ["nix", "build", "--impure", "--no-link", "--print-out-paths", ref],
        text=True,
    ).strip()
    return json.loads(Path(out).read_text())


def print_section_diff(kind: str, before: dict, after: dict) -> None:
    for name in sorted(before.keys() | after.keys()):
        if name not in before or name not in after:
            item = after.get(name) or before[name]
            action = "+" if name in after else "-"
            version = item.get("version")
            label = f"{name} {version}" if version else name
            license_label = (
                f" [{item.get('license', 'unknown')}]"
                if kind in ("mods", "assets")
                else ""
            )
            print(f"  {action} {label}{license_label}")
            continue

        changes = []
        for key in ("version", "file", "sha256", "license", "free"):
            old_val, new_val = before[name].get(key), after[name].get(key)
            if old_val == new_val:
                continue
            if key == "sha256":
                old_val, new_val = str(old_val)[:12], str(new_val)[:12]
            changes.append(f"{key}: {old_val} -> {new_val}")
        if changes:
            print(f"  ~ {name}: {'; '.join(changes)}")


def main() -> int:
    parser = argparse.ArgumentParser(
        description="Compare two modpack manifest.json files or flake installables (.manifest)."
    )
    parser.add_argument("old", metavar="<old-pack-or-manifest>")
    parser.add_argument("new", metavar="<new-pack-or-manifest>")
    args = parser.parse_args()

    old = load_manifest(args.old)
    new = load_manifest(args.new)

    print(
        f"{old['name']} ({old['version']}, {old['side']}) -> "
        f"{new['name']} ({new['version']}, {new['side']})"
    )
    for key in ("minecraftVersion", "loader", "loaderVersion"):
        if old.get(key) != new.get(key):
            print(f"{key}: {old.get(key)} -> {new.get(key)}")

    for kind in ("mods", "assets", "files", "prism"):
        print_section_diff(kind, old.get(kind, {}), new.get(kind, {}))

    for key, label in (
        ("unfreeMods", "Unfree mods"),
        ("unfreeAssets", "Unfree assets"),
        ("unknownLicenses", "Unknown licenses"),
    ):
        if new.get(key):
            print(f"\n{label} in target ({len(new[key])}): {', '.join(new[key])}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
