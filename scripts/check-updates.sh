#!/usr/bin/env nix-shell
#!nix-shell -i python3 -p python3 nix
import argparse
import json
import pathlib
import re
import subprocess
import urllib.error
import urllib.parse
import urllib.request


def get_json(url: str):
    req = urllib.request.Request(url, headers={"User-Agent": "minecraftpkgs/1.0"})
    with urllib.request.urlopen(req, timeout=20) as r:
        return json.loads(r.read())


def normalize(ver: str, mc: str) -> str:
    ver = re.sub(rf"^mc{re.escape(mc)}-", "", ver)
    ver = re.sub(rf"(\+{re.escape(mc)}|\+dp|\+rp|-(fabric|neoforge|ornithe|ploceus))$", "", ver)
    ver = re.sub(rf"\+{re.escape(mc)}$", "", ver)
    return ver


def main() -> None:
    parser = argparse.ArgumentParser(description="Check packaged mods/packs against latest Modrinth versions")
    parser.add_argument("mc_version", nargs="?", default="26.3", help="Minecraft version (default: 26.3)")
    args = parser.parse_args()

    repo = pathlib.Path(__file__).resolve().parent.parent
    system = subprocess.check_output(["nix", "eval", "--raw", "--impure", "--expr", "builtins.currentSystem"], text=True).strip()

    expr = (
        "lp: builtins.mapAttrs (cat: group: "
        "builtins.mapAttrs (name: drv: drv.version or drv.name) group) lp"
    )
    out = subprocess.check_output(
        ["nix", "eval", "--json", f'{repo}#legacyPackages.{system}."{args.mc_version}"', "--apply", expr],
        text=True,
    )
    categories = json.loads(out)

    mc_param = urllib.parse.quote(json.dumps([args.mc_version]))
    print(f"{'CATEGORY':<14} {'PACKAGE':<22} {'CURRENT':<24} {'MODRINTH LATEST':<24} STATUS")
    for cat, items in sorted(categories.items()):
        for name, current in sorted(items.items()):
            loaders = None if cat in ("resourcepacks", "datapacks") else [cat]
            url = f"https://api.modrinth.com/v2/project/{name}/version?game_versions={mc_param}"
            if loaders:
                url += "&loaders=" + urllib.parse.quote(json.dumps(loaders))
            try:
                vers = get_json(url)
                latest = vers[0]["version_number"] if vers else "-"
                up_to_date = latest == "-" or normalize(latest, args.mc_version) == normalize(current, args.mc_version)
                status = "OK" if up_to_date else "UPDATE"
            except urllib.error.HTTPError as e:
                latest = f"HTTP {e.code}"
                status = "SKIP"
            print(f"{cat:<14} {name:<22} {current:<24} {latest:<24} {status}")


if __name__ == "__main__":
    main()
