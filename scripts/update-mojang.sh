#!/usr/bin/env nix-shell
#!nix-shell -i python3 -p python3 nix
import argparse
import json
import pathlib
import re
import subprocess
import tempfile
import urllib.request

MANIFEST_URL = "https://piston-meta.mojang.com/mc/game/version_manifest_v2.json"


def nix_sri(data: bytes, filename: str) -> str:
    with tempfile.TemporaryDirectory() as tmp:
        p = pathlib.Path(tmp) / filename
        p.write_bytes(data)
        return subprocess.check_output(["nix", "hash", "file", "--sri", str(p)], text=True).strip()


def fetch_bytes(url: str) -> bytes:
    req = urllib.request.Request(url, headers={"User-Agent": "minecraftpkgs/1.0"})
    for attempt in range(3):
        try:
            with urllib.request.urlopen(req, timeout=45) as r:
                return r.read()
        except Exception:
            if attempt == 2:
                raise


def main() -> None:
    parser = argparse.ArgumentParser(description="Refresh Mojang manifest pins for builders/mojang.nix")
    parser.add_argument("versions", nargs="*", help="Extra Minecraft versions to include")
    parser.add_argument("--write", action="store_true", help="Update builders/mojang.nix in place")
    args = parser.parse_args()

    repo = pathlib.Path(__file__).resolve().parent.parent
    mojang_nix = repo / "builders" / "mojang.nix"
    text = mojang_nix.read_text()

    existing = re.findall(r'^\s+"([^"]+)"\s*=\s*\{', text, flags=re.M)
    versions = list(dict.fromkeys([*existing, *args.versions]))

    manifest_raw = fetch_bytes(MANIFEST_URL)
    manifest_hash = nix_sri(manifest_raw, "version_manifest_v2.json")
    manifest = json.loads(manifest_raw)
    by_id = {v["id"]: v for v in manifest["versions"]}

    lines = [
        "  launcherManifest = fetchurl {",
        f'    url = "{MANIFEST_URL}";',
        f'    hash = "{manifest_hash}";',
        "  };",
        "",
        "  versionManifests = {",
    ]
    for ver in versions:
        entry = by_id.get(ver)
        if not entry:
            raise SystemExit(f"Unknown Minecraft version in Mojang manifest: {ver}")
        ver_raw = fetch_bytes(entry["url"])
        ver_hash = nix_sri(ver_raw, f"{ver}.json")
        lines.extend([
            f'    "{ver}" = {{',
            f'      url = "{entry["url"]}";',
            f'      sha256 = "{ver_hash}";',
            "    };",
        ])
    lines.append("  };")
    block = "\n".join(lines)

    if args.write:
        updated = re.sub(
            r"  launcherManifest = fetchurl \{.*?\n  versionManifests = \{.*?\n  \};",
            block,
            text,
            flags=re.S,
        )
        mojang_nix.write_text(updated)
        print(f"Updated {mojang_nix}")
    else:
        print(block)


if __name__ == "__main__":
    main()
