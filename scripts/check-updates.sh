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

SLUGS = {
    "animatica-refabricated": "animaticarefabricated",
    "cultural-delights": "YttyNOFA",
    "matcha-flavoured": "matcha-vanilla-flavoured",
    "matchas-delight": "matcha-flavoured-x-farmers-delight-compat",
    "matchologics": "matchologics-matcha-flavoured-x-ecologics-compat",
    "more-matchas-delight": "more-matchas-delight-matcha-flavoured-x-more-delight-compat",
    "naturalist-matcha": "natural-matcha-matcha-flavoured-compat-x-naturalist",
    "sounds": "sound",
}

GITHUB_ONLY = {
    "chat-reporting-helper",
    "matcha-flavoured-mod-tweaks",
    "mod-menu-helper",
    "sodium-translations",
}


def get_json(url: str):
    req = urllib.request.Request(url, headers={"User-Agent": "minecraftpkgs/1.0"})
    for attempt in range(2):
        try:
            with urllib.request.urlopen(req, timeout=20) as r:
                return json.loads(r.read())
        except urllib.error.HTTPError:
            raise
        except Exception:
            if attempt == 1:
                raise


def normalize(ver: str, mc: str) -> str:
    v = ver.strip()
    v = re.sub(r"^(fabric|neoforge|ornithe|ploceus)-", "", v, flags=re.I)
    v = re.sub(rf"^(mc)?{re.escape(mc)}[-+]", "", v, flags=re.I)
    v = re.sub(r"^v(?=\d)", "", v)
    v = re.sub(r"[-+](fabric|neoforge|ornithe|ploceus|universal|neofab|refabricated|modern|dp|rp|mod|hotfix)(?:-(modern|" + re.escape(mc) + r"))?$", "", v, flags=re.I)
    v = re.sub(r"(\+mc\.?|\+|-mc\.?|-)(?:26\.\d+(?:\.\d+)?)(?:-(fabric|neoforge|universal))?$", "", v, flags=re.I)
    v = re.sub(r"[-+](fabric|neoforge|ornithe|ploceus|universal|neofab|refabricated|modern)$", "", v, flags=re.I)
    return v.lower()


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
    print(f"{'CATEGORY':<14} {'PACKAGE':<30} {'CURRENT':<26} {'MODRINTH LATEST':<26} STATUS")
    for cat, items in sorted(categories.items()):
        for name, current in sorted(items.items()):
            if name in GITHUB_ONLY:
                print(f"{cat:<14} {name:<30} {current:<26} {'(github)':<26} SKIP")
                continue
            slug = SLUGS.get(name, name)
            loaders = None if cat in ("resourcepacks", "datapacks") else [cat]
            url = f"https://api.modrinth.com/v2/project/{slug}/version?game_versions={mc_param}"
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
            print(f"{cat:<14} {name:<30} {current:<26} {latest:<26} {status}")


if __name__ == "__main__":
    main()
