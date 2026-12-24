#!/usr/bin/env nix-shell
#!nix-shell -i python3 -p python3 nix
"""Compare two modpack manifest.json files or flake installables (.manifest)."""

import json
import pathlib
import subprocess
import sys


def load_manifest(arg: str) -> dict:
    p = pathlib.Path(arg)
    if p.is_file():
        return json.loads(p.read_text())
    ref = arg if arg.endswith(".manifest") else f"{arg}.manifest"
    out = subprocess.check_output(
        ["nix", "build", "--impure", "--no-link", "--print-out-paths", ref],
        text=True,
    ).strip()
    return json.loads(pathlib.Path(out).read_text())


def main() -> int:
    if len(sys.argv) != 3:
        print(f"usage: {sys.argv[0]} <old-pack-or-manifest> <new-pack-or-manifest>", file=sys.stderr)
        return 2
    old = load_manifest(sys.argv[1])
    new = load_manifest(sys.argv[2])

    print(f"{old['name']} ({old['version']}, {old['side']}) -> "
          f"{new['name']} ({new['version']}, {new['side']})")
    for key in ("minecraftVersion", "loader", "loaderVersion"):
        if old.get(key) != new.get(key):
            print(f"{key}: {old.get(key)} -> {new.get(key)}")
    for kind in ("mods", "assets", "files", "prism"):
        before, after = old.get(kind, {}), new.get(kind, {})
        for name in sorted(before.keys() | after.keys()):
            if name not in before or name not in after:
                item = after.get(name) or before[name]
                action = "+" if name in after else "-"
                version = item.get("version")
                label = f"{name} {version}" if version else name
                license_label = f" [{item.get('license', 'unknown')}]" if kind in ("mods", "assets") else ""
                print(f"  {action} {label}{license_label}")
                continue
            changes = []
            for key in ("version", "file", "sha256", "license", "free"):
                a, b = before[name].get(key), after[name].get(key)
                if a == b:
                    continue
                if key == "sha256":
                    a, b = str(a)[:12], str(b)[:12]
                changes.append(f"{key}: {a} -> {b}")
            if changes:
                print(f"  ~ {name}: {'; '.join(changes)}")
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
