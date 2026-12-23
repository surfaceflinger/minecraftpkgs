"""Read manifest entries and verify each loader's selected mods."""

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
# These locators load a fixed embedded mod without a JarJar metadata file.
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


def providers(jar, service):
    path = NEOFORGE_SERVICE + service
    if path in jar.namelist():
        for line in jar.read(path).decode().splitlines():
            yield line.partition("#")[0].strip()


@contextmanager
def open_jar(source, label, loader=None):
    try:
        with zipfile.ZipFile(source) as jar:
            if loader == "neoforge" and isinstance(source, Path):
                for locator in providers(jar, "locating.IDependencyLocator"):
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


def forge_metadata(jar, loader):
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


def scan_jar(source, loader):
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
            for mod in forge_metadata(jar, loader).get("mods", []):
                yield Mod(
                    mod["modId"],
                    mod.get("displayName", mod["modId"]),
                    str(mod.get("version", "1")),
                    "*",
                )


def forge_jar(source, label, loader):
    with open_jar(source, label, loader) as jar:
        metadata = jar.read(JARJAR).decode() if JARJAR in jar.namelist() else None
        # FML reads the bootstrap jar's manifest and discovers its mods through JarJar.
        bootstrap = (
            loader == "neoforge"
            and isinstance(source, Path)
            and metadata is not None
            and NEOFORGE_SERVICE + "earlywindow.GraphicsBootstrapper" in jar.namelist()
        )
        data = {} if bootstrap else forge_metadata(jar, loader)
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
                nested[path] = forge_jar(
                    io.BytesIO(jar.read(path)), f"{label}!/{path}", loader
                )
        return {
            "file": label,
            "mods": mods,
            "requiresKlf": loader == "neoforge" and data.get("modLoader") == "klf",
            "providesKlf": "dev.nyon.klf.KotlinLanguageLoader"
            in providers(jar, "language.IModLanguageLoader"),
            "mixins": data.get("mixins", []),
            "metadata": metadata,
            "nested": nested,
        }


def check_mixins(source, label, loader, selected):
    with open_jar(source, label, loader) as jar:
        names = set(jar.namelist())
        empty = {}
        populated = set()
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
                populated.add(package)
            else:
                empty[package] = path
        # Common and platform configs can share a package with only one populated list.
        for package in sorted(empty.keys() - populated):
            prefix = package.replace(".", "/") + "/"
            if any(
                name.startswith(prefix)
                and name.endswith(".class")
                and not name.endswith("/package-info.class")
                for name in names
            ):
                raise ValueError(
                    f"empty mixin config '{empty[package]}' has classes in '{package}'"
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
                check_mixins(
                    io.BytesIO(jar.read(path)), f"{label}!/{path}", loader, selected
                )


def verify(spec, paths):
    fabric = spec["loader"] in FABRIC_LOADERS
    files = {path.name: path for path in paths}
    pack = {
        key: spec[key]
        for key in ("minecraftVersion", "loader", "loaderVersion", "side")
    }
    pack["ignoreMissing"] = spec.get("ignoreMissing", [])
    if spec.get("loaderDir"):
        pattern = "fabric-loader-*.jar" if fabric else "neoforge-*-universal.jar"
        for jar in Path(spec["loaderDir"]).glob(pattern):
            if jar.name in files:
                raise ValueError(f"duplicate loader filename: {jar.name}")
            files[jar.name] = jar
            pack["loaderVersion"] = None
    with tempfile.TemporaryDirectory() as folder:
        if fabric:
            pack["configDir"] = folder
            if spec.get("overrides"):
                Path(folder, "fabric_loader_dependencies.json").symlink_to(
                    spec["overrides"]
                )
            pack["jars"] = list(map(str, files.values()))
        else:
            pack["jars"] = [
                forge_jar(path, name, spec["loader"]) for name, path in files.items()
            ]
        result = subprocess.run(
            ["check-mod-versions", "fabric" if fabric else "neoforge"],
            input=json.dumps(pack),
            text=True,
            capture_output=True,
            check=False,
        )
        if result.returncode:
            raise ValueError(result.stderr.strip())
        if result.stderr:
            sys.stderr.write(result.stderr)
        selected = json.loads(result.stdout)
        if fabric or spec["loader"] == "neoforge":
            owners = {}
            for label, configs in selected.items():
                for config in configs:
                    if config in owners and (fabric or owners[config] != label):
                        raise ValueError(
                            f"duplicate mixin config '{config}' in {owners[config]} and {label}"
                        )
                    owners[config] = label
        if fabric:
            files = {path: Path(path) for path in selected}
        for label, path in files.items():
            check_mixins(path, label, spec["loader"], selected)
