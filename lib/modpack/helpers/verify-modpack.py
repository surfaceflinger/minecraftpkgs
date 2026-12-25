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


def package_files(entry: dict, subdir: str, extension: str) -> list[Path]:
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


def digest(path: Path) -> str:
    with path.open("rb") as f:
        return hashlib.file_digest(f, "sha256").hexdigest()


def file_info(path: Path, entry: dict) -> dict:
    return {"sha256": digest(path), "license": entry["license"], "free": entry["free"]}


def render_options(source: dict, pack_ids: dict[str, list[str]]) -> bytes:
    """Render client options.txt at build time using Minecraft's data version and resolved pack filenames."""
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


def collect_mods(spec: dict, sources: dict, *, check: bool) -> dict:
    """Scan mod jars, enforce filename/ID/side/version rules, and record mod sources."""
    side = spec["side"]
    loader = spec["loader"]
    mods = {}
    for entry in spec["packages"]:
        for jar in package_files(entry, "share/java", "jar"):
            key = f"mods/{jar.name}"
            if key in sources:
                raise ValueError(f"duplicate mod filename: {jar.name}")
            sources[key] = jar

            top = [m for m in scan_jar(jar, loader) if m.id]
            if not top:
                if check:
                    raise ValueError(
                        f"{jar.name}: no {loader} mod metadata or ID; check the loader"
                    )
                top = [Mod(jar.name, jar.name, "unknown", "*")]

            info = file_info(jar, entry)
            for mod in top:
                if mod.id in mods:
                    other = mods[mod.id]["file"]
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
                mods[mod.id] = {
                    "name": mod.name,
                    "version": mod.version,
                    "file": jar.name,
                    **info,
                }
    return mods


def collect_assets(spec: dict, sources: dict) -> tuple[dict, dict[str, list[str]]]:
    """Scan resourcepack/datapack/shaderpack zips and build pack-ID expansions for options.txt."""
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
    return assets, pack_ids


def collect_files(spec: dict, sources: dict, pack_ids: dict[str, list[str]]) -> dict:
    """Hash static config files and render deferred client options.txt specs."""
    files = {}
    for entry in spec.get("files", {}).values():
        key = entry["destination"]
        if key in sources:
            raise ValueError(f"duplicate file: {key}")
        source = entry["source"]
        # Deferred options.txt specs arrive as a dict from lib/modpack/files.nix; all other files are store paths.
        if isinstance(source, dict):
            content = render_options(source, pack_ids)
            sources[key] = content
            checksum = hashlib.sha256(content).hexdigest()
        else:
            sources[key] = Path(source)
            checksum = digest(sources[key])
        files[key] = {"sha256": checksum}
    return files


def stage_payload(payload: Path, sources: dict) -> None:
    """Write generated bytes and symlink static files into the verified payload directory."""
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


def summarize_licenses(mods: dict, assets: dict) -> dict:
    """Compute overall redistributability and lists of unfree or unknown-license entries."""
    unfree_mods = sorted(k for k, v in mods.items() if v["free"] is False)
    unfree_assets = sorted(k for k, v in assets.items() if v["free"] is False)
    unknown = sorted(
        k for items in (mods, assets) for k, v in items.items() if v["free"] is None
    )
    if unfree_mods or unfree_assets:
        free = False
    elif unknown:
        free = None
    else:
        free = True
    return {
        "free": free,
        "unfreeMods": unfree_mods,
        "unfreeAssets": unfree_assets,
        "unknownLicenses": unknown,
    }


def build_manifest(spec: dict, payload: Path | None = None) -> dict:
    check = not spec.get("noVerify", False)
    sources = {}

    mods = collect_mods(spec, sources, check=check)
    if check and (sources or spec.get("overrides")):
        verify(spec, sources.values())
    assets, pack_ids = collect_assets(spec, sources)
    files = collect_files(spec, sources, pack_ids)
    if payload is not None:
        stage_payload(payload, sources)

    return {
        "name": spec["name"],
        "version": spec["version"],
        "minecraftVersion": spec["minecraftVersion"],
        "loader": spec["loader"],
        "loaderVersion": spec["loaderVersion"],
        "side": spec["side"],
        **summarize_licenses(mods, assets),
        "mods": dict(sorted(mods.items())),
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
