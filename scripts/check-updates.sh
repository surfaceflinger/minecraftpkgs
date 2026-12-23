#!/usr/bin/env nix-shell
#!nix-shell -i python3 -p python3 nix
import argparse
import http.client
import json
import pathlib
import subprocess
import urllib.error
import urllib.parse
import urllib.request

SLUGS = {
    "animatica-refabricated": "animaticarefabricated",
    "cultural-delights": "YttyNOFA",
    "matcha-flavoured-mod-tweaks": "syneks-compat-mods-resource-pack",
    "matchas-delight": "matcha-flavoured-x-farmers-delight-compat",
    "matchologics": "matchologics-matcha-flavoured-x-ecologics-compat",
    "more-matchas-delight": "more-matchas-delight-matcha-flavoured-x-more-delight-compat",
    "naturalist-matcha": "natural-matcha-matcha-flavoured-compat-x-naturalist",
    "sounds": "sound",
}

GITHUB_ONLY = {
    "chat-reporting-helper",
    "mod-menu-helper",
    "sodium-translations",
}

LOADERS = {"ploceus": "ornithe", "resourcepacks": "minecraft", "datapacks": "datapack"}


def get_json(url: str):
    req = urllib.request.Request(url, headers={"User-Agent": "minecraftpkgs/1.0"})
    for attempt in range(2):
        try:
            with urllib.request.urlopen(req, timeout=20) as r:
                return json.loads(r.read())
        except urllib.error.HTTPError:
            raise
        except (OSError, ValueError, http.client.HTTPException):
            if attempt == 1:
                raise


def normalize(ver: str, mc: str, supported=()) -> str:
    v = ver.strip().lower()
    labels = {
        "fabric", "neoforge", "ornithe", "ploceus", "universal", "neofab",
        "refabricated", "modern", "dp", "rp", "mod", mc, *supported,
    }
    for prefix in ("fabric-", "neoforge-", "ornithe-", "ploceus-"):
        v = v.removeprefix(prefix)
    for prefix in (mc, "mc" + mc):
        if v.startswith((prefix + "-", prefix + "+")):
            v = v[len(prefix) + 1:]
    if v.startswith("v") and v[1:2].isdigit():
        v = v[1:]
    while (i := max(v.rfind("-"), v.rfind("+"))) > 0:
        suffix = v[i + 1:]
        if suffix not in labels and not (
            suffix.startswith("mc") and all(n.isdecimal() for n in suffix[2:].removeprefix(".").split("."))
        ):
            break
        v = v[:i]
    return v


def compare(current: str, latest: str, mc: str, supported=()) -> str:
    old, new = normalize(current, mc, supported), normalize(latest, mc, supported)
    if new == old:
        return "OK"
    versions = []
    for v in (old, new):
        hotfix = v.endswith(("+hotfix", "-hotfix"))
        parts = (v[:-7] if hotfix else v).split(".")
        if not all(n.isdecimal() for n in parts):
            return "DIFF"
        versions.append((tuple(map(int, parts)), hotfix))
    previous, release = versions
    if release == previous:
        return "OK"
    return "UPDATE" if release > previous else "AHEAD"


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

    print(f"{'CATEGORY':<14} {'PACKAGE':<30} {'CURRENT':<26} {'MODRINTH LATEST':<26} STATUS")
    for cat, items in sorted(categories.items()):
        for name, current in sorted(items.items()):
            if name in GITHUB_ONLY:
                print(f"{cat:<14} {name:<30} {current:<26} {'(github)':<26} SKIP")
                continue
            slug = SLUGS.get(name, name)
            if cat == "resourcepacks" and name == "matcha-flavoured":
                slug = "matcha-vanilla-flavoured"
            loader = LOADERS.get(cat, cat)
            query = urllib.parse.urlencode({
                "game_versions": json.dumps([args.mc_version]),
                "loaders": json.dumps([loader]),
            })
            url = f"https://api.modrinth.com/v2/project/{slug}/version?{query}"
            try:
                vers = get_json(url)
                latest = vers[0]["version_number"] if vers else "-"
                status = compare(current, latest, args.mc_version, vers[0]["game_versions"]) if vers else "UNAVAILABLE"
            except urllib.error.HTTPError as e:
                latest = f"HTTP {e.code}"
                status = "UNAVAILABLE" if e.code == 404 else "ERROR"
            except (OSError, ValueError, http.client.HTTPException) as e:
                latest = str(e)
                status = "ERROR"
            print(f"{cat:<14} {name:<30} {current:<26} {latest:<26} {status}")


if __name__ == "__main__":
    main()
