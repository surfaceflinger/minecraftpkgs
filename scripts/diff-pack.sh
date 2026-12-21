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

    om, nm = old["mods"], new["mods"]
    added = sorted(set(nm) - set(om))
    removed = sorted(set(om) - set(nm))
    updated = sorted(k for k in (set(om) & set(nm)) if om[k]["version"] != nm[k]["version"] or om[k]["sha256"] != nm[k]["sha256"])

    def fmt_lic(info: dict) -> str:
        return "" if info.get("free", True) else f" [unfree: {info.get('license', 'unfree')}]"

    print(f"{old['name']} ({old['version']}, {old['side']}) -> {new['name']} ({new['version']}, {new['side']})")
    if added:
        print(f"\nAdded ({len(added)}):")
        for k in added:
            print(f"  + {k} {nm[k]['version']}{fmt_lic(nm[k])}")
    if removed:
        print(f"\nRemoved ({len(removed)}):")
        for k in removed:
            print(f"  - {k} {om[k]['version']}{fmt_lic(om[k])}")
    if updated:
        print(f"\nUpdated ({len(updated)}):")
        for k in updated:
            print(f"  ~ {k}: {om[k]['version']} -> {nm[k]['version']}{fmt_lic(nm[k])}")
    if not (added or removed or updated):
        print("\nNo mod changes.")
    unfree = new.get("unfreeMods", [])
    if unfree:
        print(f"\nUnfree mods in target ({len(unfree)}): {', '.join(unfree)}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
