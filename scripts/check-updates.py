#!/usr/bin/env nix-shell
#!nix-shell -i python3 -p python3 nix
"""Compare packaged mods and pack assets against latest Modrinth versions."""

import argparse
import http.client
import json
import subprocess
import urllib.error
import urllib.parse
import urllib.request
from pathlib import Path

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

LOADER_PREFIXES = ("fabric-", "neoforge-", "ornithe-", "ploceus-")
STATIC_VERSION_LABELS = frozenset(
    {
        "fabric",
        "neoforge",
        "ornithe",
        "ploceus",
        "universal",
        "neofab",
        "refabricated",
        "modern",
        "dp",
        "rp",
        "mod",
    }
)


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


def is_mc_tag_suffix(suffix: str) -> bool:
    """Match trailing Minecraft version tags like 'mc26.3' or 'mc.26.2'."""
    if not suffix.startswith("mc"):
        return False
    version_part = suffix[2:].removeprefix(".")
    return all(part.isdecimal() for part in version_part.split("."))


def normalize(ver: str, mc: str, supported=()) -> str:
    """Strip loader/Minecraft prefixes and trailing build labels to isolate the core version."""
    v = ver.strip().lower()
    labels = STATIC_VERSION_LABELS | {mc, *supported}

    for prefix in LOADER_PREFIXES:
        v = v.removeprefix(prefix)

    for mc_prefix in (mc, "mc" + mc):
        if v.startswith((mc_prefix + "-", mc_prefix + "+")):
            v = v[len(mc_prefix) + 1 :]

    if v.startswith("v") and v[1:2].isdigit():
        v = v[1:]

    while True:
        sep_index = max(v.rfind("-"), v.rfind("+"))
        if sep_index <= 0:
            break
        suffix = v[sep_index + 1 :]
        if suffix not in labels and not is_mc_tag_suffix(suffix):
            break
        v = v[:sep_index]
    return v


def parse_comparable_version(ver: str) -> tuple[tuple[int, ...], bool] | None:
    """Parse dotted numeric version plus optional hotfix flag (hotfix sorts after its base release)."""
    is_hotfix = ver.endswith(("+hotfix", "-hotfix"))
    core = ver[:-7] if is_hotfix else ver
    parts = core.split(".")
    if not all(part.isdecimal() for part in parts):
        return None
    return tuple(map(int, parts)), is_hotfix


def compare(current: str, latest: str, mc: str, supported=()) -> str:
    old = normalize(current, mc, supported)
    new = normalize(latest, mc, supported)
    if new == old:
        return "OK"

    previous = parse_comparable_version(old)
    release = parse_comparable_version(new)
    if previous is None or release is None:
        return "DIFF"
    if release == previous:
        return "OK"
    return "UPDATE" if release > previous else "AHEAD"


def main() -> None:
    parser = argparse.ArgumentParser(
        description="Check packaged mods/packs against latest Modrinth versions"
    )
    parser.add_argument(
        "mc_version",
        nargs="?",
        default="26.3",
        help="Minecraft version (default: 26.3)",
    )
    args = parser.parse_args()

    repo = Path(__file__).resolve().parent.parent
    system = subprocess.check_output(
        ["nix", "eval", "--raw", "--impure", "--expr", "builtins.currentSystem"],
        text=True,
    ).strip()

    expr = (
        "lp: builtins.mapAttrs (cat: group: "
        "builtins.mapAttrs (name: drv: drv.version or drv.name) group) lp"
    )
    out = subprocess.check_output(
        [
            "nix",
            "eval",
            "--json",
            f'{repo}#legacyPackages.{system}."{args.mc_version}"',
            "--apply",
            expr,
        ],
        text=True,
    )
    categories = json.loads(out)

    print(
        f"{'CATEGORY':<14} {'PACKAGE':<30} {'CURRENT':<26} {'MODRINTH LATEST':<26} STATUS"
    )
    for cat, items in sorted(categories.items()):
        for name, current in sorted(items.items()):
            if name in GITHUB_ONLY:
                print(f"{cat:<14} {name:<30} {current:<26} {'(github)':<26} SKIP")
                continue
            slug = SLUGS.get(name, name)
            if cat == "resourcepacks" and name == "matcha-flavoured":
                slug = "matcha-vanilla-flavoured"
            loader = LOADERS.get(cat, cat)
            query = urllib.parse.urlencode(
                {
                    "game_versions": json.dumps([args.mc_version]),
                    "loaders": json.dumps([loader]),
                }
            )
            url = f"https://api.modrinth.com/v2/project/{urllib.parse.quote(slug, safe='')}/version?{query}"
            try:
                vers = get_json(url)
                latest = vers[0]["version_number"] if vers else "-"
                status = (
                    compare(current, latest, args.mc_version, vers[0]["game_versions"])
                    if vers
                    else "UNAVAILABLE"
                )
            except urllib.error.HTTPError as e:
                latest = f"HTTP {e.code}"
                status = "UNAVAILABLE" if e.code == 404 else "ERROR"
            except (OSError, ValueError, http.client.HTTPException) as e:
                latest = str(e)
                status = "ERROR"
            print(f"{cat:<14} {name:<30} {current:<26} {latest:<26} {status}")


if __name__ == "__main__":
    main()
