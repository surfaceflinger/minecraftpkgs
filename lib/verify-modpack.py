#!/usr/bin/env nix-shell
#!nix-shell -i python3 -p python3
"""Build the modpack manifest and stage exactly the files it describes."""

import argparse
import hashlib
import json
import sys
import zipfile
from pathlib import Path

from dependencies import Mod, scan_jar, verify

BAD_VERSION_MARKERS = ("${", "-local", ".local", "+local", "-snapshot")


def package_files(entry, subdir, extension):
    package = Path(entry["dir"])
    directory = package / subdir
    if directory.is_dir():
        files = sorted(directory.glob(f"[!.]*.{extension}"))
        if not files:
            raise ValueError(f"{directory}: no {extension} files found")
    else:
        files = [package]
    for path in files:
        if not path.is_file() or path.suffix != f".{extension}":
            raise ValueError(f"expected a .{extension} file: {path}")
    return files


def digest(path):
    with path.open("rb") as f:
        return hashlib.file_digest(f, "sha256").hexdigest()


def file_info(path, entry):
    return {"sha256": digest(path), "license": entry["license"], "free": entry["free"]}


def render_options(source, pack_ids):
    settings = dict(source["settings"])
    if "version" not in settings:
        with zipfile.ZipFile(source["clientJar"]) as client:
            settings["version"] = json.loads(client.read("version.json"))[
                "world_version"
            ]
    for key in ("resourcePacks", "incompatibleResourcePacks"):
        if isinstance(settings.get(key), list):
            settings[key] = [
                name for item in settings[key] for name in pack_ids.get(item, [item])
            ]
    return "".join(
        f"{key}:{value if isinstance(value, str) else json.dumps(value, separators=(',', ':'))}\n"
        for key, value in sorted(settings.items())
    ).encode()


def build_manifest(spec: dict, payload: Path | None = None) -> dict:
    side = spec["side"]
    check = not spec.get("noVerify", False)
    sources = {}
    manifest = {}
    for entry in spec["packages"]:
        for jar in package_files(entry, "share/java", "jar"):
            key = f"mods/{jar.name}"
            if key in sources:
                raise ValueError(f"duplicate mod filename: {jar.name}")
            sources[key] = jar
            top = [m for m in scan_jar(jar, spec["loader"]) if m.id]
            if not top:
                if check:
                    raise ValueError(
                        f"{jar.name}: no {spec['loader']} mod metadata or ID; check the loader"
                    )
                top = [Mod(jar.name, jar.name, "unknown", "*")]
            info = file_info(jar, entry)
            for mod in top:
                if mod.id in manifest:
                    other = manifest[mod.id]["file"]
                    raise ValueError(
                        f"duplicate mod ID '{mod.id}' in {other} and {jar.name}"
                    )
                if check and mod.side not in ("*", side):
                    raise ValueError(
                        f"{jar.name}: {mod.side}-only mod '{mod.id}' included in {side} pack"
                    )
                if check and not mod.version.strip():
                    raise ValueError(f"{jar.name}: mod '{mod.id}' is missing a version")
                if check and any(b in mod.version.lower() for b in BAD_VERSION_MARKERS):
                    raise ValueError(
                        f"{jar.name}: mod '{mod.id}' has non-release version '{mod.version}'"
                    )
                manifest[mod.id] = {
                    "name": mod.name,
                    "version": mod.version,
                    "file": jar.name,
                    **info,
                }

    if check and (sources or spec.get("overrides")):
        verify(spec, sources.values())
    assets = {}
    pack_ids = {}
    for kind, entries in spec.get("assets", {}).items():
        for entry in entries:
            names = []
            for path in package_files(entry, f"share/minecraft/{kind}", "zip"):
                name = (
                    entry.get("file", path.name)
                    if path == Path(entry["dir"])
                    else path.name
                )
                key = f"{kind}/{name}"
                if key in sources:
                    raise ValueError(f"duplicate asset: {key}")
                sources[key] = path
                assets[key] = {"version": entry["version"], **file_info(path, entry)}
                names.append(f"file/{name}")
            if kind == "resourcepacks" and "file" in entry:
                pack_id = f"file/{entry['file']}"
                if pack_id in pack_ids:
                    raise ValueError(f"ambiguous resource pack ID: {pack_id}")
                pack_ids[pack_id] = names

    files = {}
    for entry in spec.get("files", {}).values():
        key = entry["destination"]
        if key in sources:
            raise ValueError(f"duplicate file: {key}")
        source = entry["source"]
        if isinstance(source, dict):
            content = render_options(source, pack_ids)
            sources[key] = content
            checksum = hashlib.sha256(content).hexdigest()
        else:
            sources[key] = Path(source)
            checksum = digest(sources[key])
        files[key] = {"sha256": checksum}

    if payload is not None:
        (payload / "mods").mkdir(parents=True)
        for key, src in sources.items():
            rel = Path(key)
            if rel.is_absolute() or ".." in rel.parts:
                raise ValueError(f"invalid destination: {key}")
            dest = payload / rel
            dest.parent.mkdir(exist_ok=True, parents=True)
            if isinstance(src, bytes):
                with dest.open("xb") as output:
                    output.write(src)
            else:
                dest.symlink_to(src)

    unfree = sorted(k for k, v in manifest.items() if v["free"] is False)
    unfree_assets = sorted(k for k, v in assets.items() if v["free"] is False)
    unknown = sorted(
        k for items in (manifest, assets) for k, v in items.items() if v["free"] is None
    )
    return {
        "name": spec["name"],
        "version": spec["version"],
        "minecraftVersion": spec["minecraftVersion"],
        "loader": spec["loader"],
        "loaderVersion": spec["loaderVersion"],
        "side": side,
        "free": False if unfree or unfree_assets else None if unknown else True,
        "unfreeMods": unfree,
        "unfreeAssets": unfree_assets,
        "unknownLicenses": unknown,
        "mods": dict(sorted(manifest.items())),
        "assets": dict(sorted(assets.items())),
        "files": dict(sorted(files.items())),
    }


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--spec", required=True, type=Path)
    ap.add_argument("--manifest-out", type=Path)
    ap.add_argument("--payload", type=Path)
    args = ap.parse_args()
    spec = json.loads(args.spec.read_text())
    try:
        manifest = build_manifest(spec, args.payload)
    except (OSError, ValueError, zipfile.BadZipFile) as e:
        print(
            f"modpack '{spec['name']}' ({spec['side']}) verification failed:\n{e}",
            file=sys.stderr,
        )
        return 1
    if args.manifest_out:
        args.manifest_out.write_text(json.dumps(manifest, indent=2) + "\n")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
