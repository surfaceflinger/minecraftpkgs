"""Loader-verification facade: scan mod jars and delegate resolution to check-mod-versions.

Public boundary for callers (`lib/modpack/helpers/verify-modpack.py`): `Mod`, `scan_jar`, `verify`.
Fabric/NeoForge metadata quirks, JarJar recursion, custom dependency locators, and mixin
validation stay encapsulated behind this module.
"""

import io
import json
import subprocess
import sys
import tempfile
import tomllib
import zipfile
from contextlib import contextmanager
from dataclasses import dataclass
from pathlib import Path

FABRIC_LOADERS = {"fabric", "ornithe", "ploceus"}
MOD_METADATA = {
    "neoforge": "META-INF/neoforge.mods.toml",
    "forge": "META-INF/mods.toml",
}
JARJAR = "META-INF/jarjar/metadata.json"
NEOFORGE_SERVICE = "META-INF/services/net.neoforged.neoforgespi."
# Custom NeoForge IDependencyLocator mods bypass META-INF/jarjar/metadata.json and extract a fixed embedded jar.
EMBEDDED_MODS = {
    "dev.kostromdan.mods.crash_assistant.core_mod.services.CrashAssistantDependencyLocator": "META-INF/jarjar/crash_assistant-neoforge.jar",
    "io.github.thebossmagnus.mods.config_manager.core_mod.services.ConfigManagerDependencyLocator": "META-INF/jarjar/config_manager-neoforge.jar",
}


@dataclass
class Mod:
    id: str
    name: str
    version: str
    side: str


def service_providers(jar: zipfile.ZipFile, service: str):
    path = NEOFORGE_SERVICE + service
    if path in jar.namelist():
        for line in jar.read(path).decode().splitlines():
            yield line.partition("#")[0].strip()


@contextmanager
def open_jar(source, label: str, loader: str | None = None):
    """Open a jar (path or BytesIO), unwrapping known NeoForge custom-locator wrapper jars."""
    try:
        with zipfile.ZipFile(source) as jar:
            if loader == "neoforge" and isinstance(source, Path):
                for locator in service_providers(jar, "locating.IDependencyLocator"):
                    if path := EMBEDDED_MODS.get(locator):
                        with open_jar(io.BytesIO(jar.read(path)), path) as inner:
                            yield inner
                        return
            yield jar
    except (
        zipfile.BadZipFile,
        KeyError,
        ValueError,
        TypeError,
        AttributeError,
    ) as error:
        raise ValueError(f"{label}: {error}") from error


def read_forge_metadata(jar: zipfile.ZipFile, loader: str) -> dict:
    path = MOD_METADATA.get(loader)
    if path not in jar.namelist():
        return {}
    data = tomllib.loads(jar.read(path).decode())
    for mod in data.get("mods", []):
        if (
            mod.get("version") == "${file.jarVersion}"
            and "META-INF/MANIFEST.MF" in jar.namelist()
        ):
            for line in jar.read("META-INF/MANIFEST.MF").decode().splitlines():
                if line.startswith("Implementation-Version:"):
                    mod["version"] = line.partition(":")[2].strip()
                    break
    return data


def scan_jar(source: Path, loader: str):
    """Yield top-level Mod metadata entries from a Fabric or Forge/NeoForge jar."""
    with open_jar(source, source.name) as jar:
        if loader in FABRIC_LOADERS:
            if "fabric.mod.json" not in jar.namelist():
                return
            data = json.loads(jar.read("fabric.mod.json"), strict=False)
            env = (
                str(data.get("environment", "*")).lower()
                if data.get("schemaVersion") == 1
                else data.get("side")
            )
            yield Mod(
                data["id"],
                data.get("name", data["id"]),
                str(data.get("version") or ""),
                env if env in ("client", "server") else "*",
            )
        else:
            for mod in read_forge_metadata(jar, loader).get("mods", []):
                yield Mod(
                    mod["modId"],
                    mod.get("displayName", mod["modId"]),
                    str(mod.get("version", "1")),
                    "*",
                )


def extract_forge_jar_spec(source, label: str, loader: str) -> dict:
    """Recursively extract NeoForge/Forge metadata and JarJar trees for NeoForgeCheck."""
    with open_jar(source, label, loader) as jar:
        metadata = jar.read(JARJAR).decode() if JARJAR in jar.namelist() else None
        # Early-window bootstrap wrappers carry placeholder metadata; FML loads their real mods via JarJar.
        is_bootstrap_wrapper = (
            loader == "neoforge"
            and isinstance(source, Path)
            and metadata is not None
            and NEOFORGE_SERVICE + "earlywindow.GraphicsBootstrapper" in jar.namelist()
        )
        data = {} if is_bootstrap_wrapper else read_forge_metadata(jar, loader)
        if loader == "forge":
            for rules in data.get("dependencies", {}).values():
                for dep in rules:
                    if not dep.get("mandatory", True):
                        dep["type"] = "optional"
        mods = [
            {
                "id": mod["modId"],
                "version": mod.get("version", "1"),
                "dependencies": data.get("dependencies", {}).get(mod["modId"], []),
            }
            for mod in data.get("mods", [])
        ]
        nested = {}
        if metadata is not None:
            for entry in json.loads(metadata)["jars"]:
                path = entry["path"]
                nested[path] = extract_forge_jar_spec(
                    io.BytesIO(jar.read(path)), f"{label}!/{path}", loader
                )
        return {
            "file": label,
            "mods": mods,
            "requiresKlf": loader == "neoforge" and data.get("modLoader") == "klf",
            "providesKlf": "dev.nyon.klf.KotlinLanguageLoader"
            in service_providers(jar, "language.IModLanguageLoader"),
            "mixins": data.get("mixins", []),
            "metadata": metadata,
            "nested": nested,
        }


def validate_jar_mixins(source, label: str, loader: str, selected: dict) -> None:
    """Verify declared mixin configs exist, are non-empty when classes exist, and nested jars open cleanly."""
    with open_jar(source, label, loader) as jar:
        names = set(jar.namelist())
        empty_packages = {}
        populated_packages = set()
        for path in selected.get(label, ()):
            if path not in names:
                raise ValueError(f"missing mixin config '{path}'")
            config = json.loads(jar.read(path), strict=False)
            package = config.get("package")
            if not package:
                continue
            if any(
                config.get(key)
                for key in ("plugin", "parent", "mixins", "client", "server")
            ):
                populated_packages.add(package)
            else:
                empty_packages[package] = path

        # Common and platform configs can share a package with only one populated list.
        for package in sorted(empty_packages.keys() - populated_packages):
            prefix = package.replace(".", "/") + "/"
            if any(
                name.startswith(prefix)
                and name.endswith(".class")
                and not name.endswith("/package-info.class")
                for name in names
            ):
                raise ValueError(
                    f"empty mixin config '{empty_packages[package]}' has classes in '{package}'"
                )

        if loader in FABRIC_LOADERS:
            data = json.loads(jar.read("fabric.mod.json"), strict=False)
            if data.get("schemaVersion") != 1:
                return
            for entry in data.get("jars", []):
                path = entry["file"]
                with open_jar(io.BytesIO(jar.read(path)), f"{label}!/{path}"):
                    pass
        elif JARJAR in names:
            for entry in json.loads(jar.read(JARJAR))["jars"]:
                path = entry["path"]
                validate_jar_mixins(
                    io.BytesIO(jar.read(path)), f"{label}!/{path}", loader, selected
                )


def collect_jars_with_loader(
    spec: dict, paths, *, is_fabric: bool
) -> tuple[dict[str, Path], str | None]:
    """Combine mod jars with any bundled loader jar so resolver sees loader-embedded libraries."""
    jar_paths = {path.name: path for path in paths}
    loader_version = spec["loaderVersion"]
    if spec.get("loaderDir"):
        pattern = "fabric-loader-*.jar" if is_fabric else "neoforge-*-universal.jar"
        for jar in Path(spec["loaderDir"]).glob(pattern):
            if jar.name in jar_paths:
                raise ValueError(f"duplicate loader filename: {jar.name}")
            jar_paths[jar.name] = jar
            # Bundled loader jar supplies its own version metadata instead of a synthetic builtin.
            loader_version = None
    return jar_paths, loader_version


def check_duplicate_mixin_configs(selected: dict[str, list[str]]) -> None:
    owners = {}
    for label, configs in selected.items():
        for config in configs:
            if config in owners and owners[config] != label:
                raise ValueError(
                    f"duplicate mixin config '{config}' in {owners[config]} and {label}"
                )
            owners[config] = label


def run_loader_resolver(pack: dict, *, is_fabric: bool) -> dict[str, list[str]]:
    result = subprocess.run(
        ["check-mod-versions", "fabric" if is_fabric else "neoforge"],
        input=json.dumps(pack),
        text=True,
        capture_output=True,
        check=False,
    )
    if result.returncode:
        raise ValueError(result.stderr.strip())
    if result.stderr:
        sys.stderr.write(result.stderr)
    return json.loads(result.stdout)


def verify(spec: dict, paths) -> None:
    """Resolve mod dependencies via the real loader checker and validate active mixin configs."""
    loader = spec["loader"]
    is_fabric = loader in FABRIC_LOADERS
    jar_paths, loader_version = collect_jars_with_loader(
        spec, paths, is_fabric=is_fabric
    )
    pack = {
        "minecraftVersion": spec["minecraftVersion"],
        "loader": loader,
        "loaderVersion": loader_version,
        "side": spec["side"],
        "ignoreMissing": spec.get("ignoreMissing", []),
    }

    # Keep the temp directory alive through mixin checks because FabricCheck extracts nested jars into it.
    with tempfile.TemporaryDirectory() as folder:
        if is_fabric:
            pack["configDir"] = folder
            if spec.get("overrides"):
                Path(folder, "fabric_loader_dependencies.json").symlink_to(
                    spec["overrides"]
                )
            pack["jars"] = list(map(str, jar_paths.values()))
        else:
            pack["jars"] = [
                extract_forge_jar_spec(path, name, loader)
                for name, path in jar_paths.items()
            ]

        selected = run_loader_resolver(pack, is_fabric=is_fabric)
        if is_fabric or loader == "neoforge":
            check_duplicate_mixin_configs(selected)

        jars_to_check = (
            {path: Path(path) for path in selected} if is_fabric else jar_paths
        )
        for label, path in jars_to_check.items():
            validate_jar_mixins(path, label, loader, selected)
