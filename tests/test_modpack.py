#!/usr/bin/env nix-shell
#!nix-shell -i python3 -p python3

import io
import json
import runpy
import sys
import tempfile
import unittest
import zipfile
from pathlib import Path

sys.path.insert(0, "lib")
build_manifest = runpy.run_path("lib/verify-modpack.py")["build_manifest"]
BOOTSTRAP = (
    "META-INF/services/net.neoforged.neoforgespi.earlywindow.GraphicsBootstrapper"
)
LOCATOR = "META-INF/services/net.neoforged.neoforgespi.locating.IDependencyLocator"


def archive(files):
    result = io.BytesIO()
    with zipfile.ZipFile(result, "w") as jar:
        for name, content in files.items():
            jar.writestr(name, content)
    return result.getvalue()


def fabric_mod(mod_id, **metadata):
    return json.dumps({"schemaVersion": 1, "id": mod_id, "version": "1", **metadata})


def neo_mod(mod_id, extra="", version="1", files=None, loader="javafml"):
    return {
        "META-INF/neoforge.mods.toml": f'modLoader="{loader}"\nlicense="MIT"\n[[mods]]\nmodId="{mod_id}"\nversion="{version}"\n{extra}',
        **(files or {}),
    }


def jarjar(mod_id, version, constraint, extra="", files=None):
    path = f"META-INF/jarjar/{mod_id}.jar"
    entry = {
        "identifier": {"group": "org.example", "artifact": mod_id},
        "version": {"range": constraint, "artifactVersion": version},
        "path": path,
        "isObfuscated": False,
    }
    return {
        "META-INF/jarjar/metadata.json": json.dumps({"jars": [entry]}),
        path: archive(neo_mod(mod_id, extra, version, files)),
    }


class Manifest(unittest.TestCase):
    def setUp(self):
        self.directory = tempfile.TemporaryDirectory()
        self.addCleanup(self.directory.cleanup)
        self.spec = {
            "name": "test",
            "version": "1",
            "minecraftVersion": "26.3",
            "loader": "fabric",
            "loaderVersion": "0.20.1",
            "side": "client",
            "packages": [],
        }

    def add_archive(self, name, files):
        jar = Path(self.directory.name) / name
        jar.parent.mkdir(exist_ok=True)
        jar.write_bytes(archive(files))
        self.spec["packages"].append({"dir": str(jar), "license": "MIT", "free": True})
        return jar

    def add_jar(self, name, mod_id, **metadata):
        return self.add_archive(
            name, {"fabric.mod.json": fabric_mod(mod_id, **metadata)}
        )

    def add_nested(self, child_id, **metadata):
        self.add_archive(
            "host.jar",
            {
                "fabric.mod.json": fabric_mod("host", jars=[{"file": "child.jar"}]),
                "child.jar": archive(
                    {"fabric.mod.json": fabric_mod(child_id, **metadata)}
                ),
            },
        )

    def add_neo(self, mod_id, extra="", version="1", files=None):
        self.spec.update(loader="neoforge", loaderVersion="26.3.0.119")
        return self.add_archive(mod_id + ".jar", neo_mod(mod_id, extra, version, files))

    def test_neoforge(self):
        version = "26.3.0.119"
        cases = {
            (version, "[26.3.0.23-beta,26.3.0.120)"): True,
            (version, "(,1],[26.3.0.119,)"): True,
            (version, "[26.3.0.118,26.3.0.119)"): False,
            (version, "[26.3.0.120,)"): False,
            (version, "[99.0,)"): False,
            ("26.3", "~26.3"): True,
            ("1.2.3.Final", "[1.2,2)"): True,
            ("1.0.0", "[1.0-release]"): True,
        }
        deps = ""
        for i, ((version, predicate), matches) in enumerate(cases.items()):
            self.add_neo(f"dep{i}", version=version)
            kind = "required" if matches else "incompatible"
            deps += f'[[dependencies.consumer]]\nmodId="dep{i}"\ntype="{kind}"\nversionRange="{predicate}"\n'
        self.add_neo("consumer", deps)
        self.assertIn("consumer", build_manifest(self.spec)["mods"])

    def test_fabric(self):
        cases = {
            ("26.3.0.0", ">=26.3 <26.3.0.1"): True,
            ("26.3.0.1+build", "26.3.0.x"): True,
            ("26.3.0.1.5", "~26.3.0.1.4"): True,
            ("26.3.0.1-rc.1", ">=26.3.0.1"): False,
            ("26.3.0", ">=26.3.0.1"): False,
            ("26.3", "~26"): False,
            ("26.3", ">=26.3 || >=99"): False,
            ("0.7.1+beta.1+26.3-fabric", ">=0.7.0"): True,
        }
        depends = {"minecraft": "26.3", "java": ">=25", "fabricloader": "0.20.1"}
        breaks = {}
        for i, ((version, predicate), matches) in enumerate(cases.items()):
            self.add_jar(f"dep{i}.jar", f"dep{i}", version=version)
            (depends if matches else breaks)[f"dep{i}"] = predicate
        self.add_jar("consumer.jar", "consumer", depends=depends, breaks=breaks)
        self.assertIn("consumer", build_manifest(self.spec)["mods"])

    def test_wrong_loader_and_unverified_audit(self):
        self.add_jar("wrong.jar", "fabricmod")
        self.spec.update(loader="neoforge", loaderVersion="26.3.0.119")
        self.spec["packages"][0].update(license="unfree", free=False)
        with self.assertRaisesRegex(ValueError, "wrong.jar.*neoforge"):
            build_manifest(self.spec)
        self.spec["noVerify"] = True
        self.assertEqual(build_manifest(self.spec)["unfreeMods"], ["wrong.jar"])

    def test_only_visible_jars_are_installed(self):
        jar = self.add_jar("visible.jar", "visible")
        folder = jar.parent / "share/java"
        folder.mkdir(parents=True)
        (folder / ".hidden.jar").write_bytes(b"ignored")
        jar.rename(folder / jar.name)
        self.spec["packages"][0]["dir"] = str(jar.parent)
        self.assertEqual(list(build_manifest(self.spec)["mods"]), ["visible"])

    def test_wrong_side(self):
        self.add_jar("server.jar", "dedicated", environment="SERVER")
        with self.assertRaisesRegex(ValueError, "server-only"):
            build_manifest(self.spec)

    def test_nested_provider_side(self):
        self.add_nested("child", environment="client", provides=["alias"])
        self.add_jar("consumer.jar", "consumer", depends={"alias": "*"})
        self.assertEqual(list(build_manifest(self.spec)["mods"]), ["consumer", "host"])
        self.spec["side"] = "server"
        with self.assertRaisesRegex(ValueError, "alias, which is missing"):
            build_manifest(self.spec)

    def test_optional_nested_mod(self):
        self.add_nested("child", depends={"missing": "*"}, mixins=["missing.json"])
        self.assertEqual(list(build_manifest(self.spec)["mods"]), ["host"])
        self.add_jar("consumer.jar", "consumer", depends={"child": "*"})
        with self.assertRaisesRegex(ValueError, "missing, which is missing"):
            build_manifest(self.spec)

    def test_shared_nested_mod_with_different_paths(self):
        child = archive(
            {"fabric.mod.json": fabric_mod("child", mixins=["missing.json"])}
        )
        for name in ("one", "two"):
            path = f"{name}-child.jar"
            self.add_archive(
                name + ".jar",
                {
                    "fabric.mod.json": fabric_mod(name, jars=[{"file": path}]),
                    path: child,
                },
            )
        with self.assertRaisesRegex(ValueError, "missing mixin config 'missing.json'"):
            build_manifest(self.spec)

    def test_duplicate_alias(self):
        self.add_jar("one.jar", "one", provides=["shared"])
        self.add_jar("two.jar", "two", provides=["shared"])
        with self.assertRaisesRegex(ValueError, "incompatible"):
            build_manifest(self.spec)

    def test_alias_and_id_require_one_candidate(self):
        self.add_jar("libmod.jar", "libmod", provides=["alias"])
        self.add_nested("libmod", version="2", provides=["alias"])
        self.add_jar(
            "consumer.jar", "consumer", depends={"alias": "<2", "libmod": ">=2"}
        )
        with self.assertRaisesRegex(ValueError, "incompatible"):
            build_manifest(self.spec)

    def test_fabric_overrides(self):
        self.add_jar("consumer.jar", "consumer", depends={"absent": "*"})
        overrides = Path(self.directory.name) / "rendered.json"
        self.spec["overrides"] = str(overrides)
        rules = {"-depends": {"absent": "*"}, "+depends": {"minecraft": "26.3"}}
        data = {"version": 1, "overrides": {"consumer": rules}}
        overrides.write_text(json.dumps(data))
        self.assertIn("consumer", build_manifest(self.spec)["mods"])
        rules["+depends"]["minecraft"] = ">=99"
        overrides.write_text(json.dumps(data))
        with self.assertRaisesRegex(ValueError, "minecraft"):
            build_manifest(self.spec)

    def test_invalid_overrides_without_mods(self):
        overrides = Path(self.directory.name) / "rendered.json"
        overrides.write_text('{"overrides":{},"version":1}')
        self.spec["overrides"] = str(overrides)
        with self.assertRaisesRegex(ValueError, "First key must be"):
            build_manifest(self.spec)

    def test_implicit_schema_zero(self):
        self.add_archive(
            "old.jar",
            {
                "fabric.mod.json": json.dumps(
                    {
                        "id": "legacy",
                        "version": "1",
                        "requires": {"absent": "*"},
                    }
                )
            },
        )
        with self.assertRaisesRegex(ValueError, "absent, which is missing"):
            build_manifest(self.spec)

    def test_unsupported_schema(self):
        self.add_jar("new.jar", "future", schemaVersion=2)
        with self.assertRaisesRegex(ValueError, "newer schema version"):
            build_manifest(self.spec)

    def test_ignore_only_missing(self):
        self.add_jar("consumer.jar", "consumer", depends={"other": ">=2"})
        self.spec["ignoreMissing"] = ["other"]
        self.assertEqual(list(build_manifest(self.spec)["mods"]), ["consumer"])
        self.add_jar("other.jar", "other")
        with self.assertRaisesRegex(ValueError, "wrong version"):
            build_manifest(self.spec)

    def test_consumers_must_agree_on_a_provider(self):
        self.add_jar("two.jar", "two", depends={"dep": ">=2"})
        self.add_jar("dep.jar", "dep")
        self.add_nested("dep", version="2")
        self.assertEqual(
            list(build_manifest(self.spec)["mods"]), ["dep", "host", "two"]
        )
        self.add_jar("one.jar", "one", depends={"dep": "<2"})
        with self.assertRaisesRegex(ValueError, "incompatible"):
            build_manifest(self.spec)

    def test_required_by_default(self):
        self.add_neo(
            "example", '[[dependencies.example]]\nmodId="other"\nmandatory=false'
        )
        with self.assertRaisesRegex(ValueError, "missing required dependency 'other'"):
            build_manifest(self.spec)
        self.spec["ignoreMissing"] = ["other"]
        self.assertIn("example", build_manifest(self.spec)["mods"])

    def test_optional_neoforge_version(self):
        self.add_neo(
            "consumer",
            '[[dependencies.consumer]]\nmodId="other"\ntype="optional"\nversionRange="[2,)"',
        )
        self.assertIn("consumer", build_manifest(self.spec)["mods"])
        self.spec["ignoreMissing"] = ["other"]
        self.add_neo("other")
        with self.assertRaisesRegex(ValueError, "requires 'other'"):
            build_manifest(self.spec)

    def test_forge_only_jar(self):
        self.spec["loader"] = "neoforge"
        self.add_archive(
            "forge.jar", {"META-INF/mods.toml": '[[mods]]\nmodId="legacy"\nversion="1"'}
        )
        with self.assertRaisesRegex(ValueError, "forge.jar.*neoforge"):
            build_manifest(self.spec)
        self.spec["loader"] = "forge"
        self.assertEqual(list(build_manifest(self.spec)["mods"]), ["legacy"])

    def test_extensionless_datapack(self):
        self.spec["assets"] = {"datapacks": []}
        for name in ("valid.zip", "source"):
            path = Path(self.directory.name) / name
            path.write_bytes(archive({"pack.mcmeta": "{}"}))
            self.spec["assets"]["datapacks"].append(
                {"dir": str(path), "version": "1", "license": "MIT", "free": True}
            )
        with self.assertRaisesRegex(ValueError, r"expected a \.zip file: .*source"):
            build_manifest(self.spec)

    def test_asset_license(self):
        path = Path(self.directory.name) / "world.zip"
        with zipfile.ZipFile(path, "w") as pack:
            pack.writestr("pack.mcmeta", "{}")
        entry = {"dir": str(path), "version": "1", "license": "unknown", "free": None}
        self.spec["assets"] = {"datapacks": [entry]}
        self.assertIsNone(build_manifest(self.spec)["free"])
        entry.update(license="CC-BY-NC-SA-4.0", free=False)
        result = build_manifest(self.spec)
        self.assertFalse(result["free"])
        self.assertEqual(result["unfreeAssets"], ["datapacks/world.zip"])

    def test_neoforge_conflict_and_side(self):
        self.spec["ignoreMissing"] = ["minecraft"]
        self.add_neo(
            "both",
            """
                [[dependencies.both]]
                modId = "minecraft"
                side = "SERVER"
                type = "incompatible"
                versionRange = "[26.3,)"
            """,
            files={"fabric.mod.json": fabric_mod("fabricmod")},
        )
        self.assertEqual(list(build_manifest(self.spec)["mods"]), ["both"])
        self.spec["side"] = "server"
        with self.assertRaisesRegex(ValueError, "incompatible with 'minecraft'"):
            build_manifest(self.spec)

    def test_neoforge_invalid_dependency_order(self):
        self.add_neo(
            "example", '[[dependencies.example]]\nmodId="minecraft"\nordering="after"'
        )
        with self.assertRaisesRegex(ValueError, "invalid dependency.*ordering=after"):
            build_manifest(self.spec)

    def test_neoforge_invalid_dependency_side(self):
        self.add_neo("one", '[[dependencies.one]]\nmodId="minecraft"\nside="client"')
        with self.assertRaisesRegex(ValueError, "invalid dependency.*side=client"):
            build_manifest(self.spec)

    def test_neoforge_language_provider(self):
        service = (
            "META-INF/services/net.neoforged.neoforgespi.language.IModLanguageLoader"
        )
        provider = {service: "dev.nyon.klf.KotlinLanguageLoader\n"}
        self.add_neo("one", files=jarjar("libmod", "1", "[1,3)", files=provider))
        self.add_neo(
            "two", files=jarjar("libmod", "2", "[2]", files={service: "other.Loader"})
        )
        self.add_archive("zoomify.jar", neo_mod("zoomify", loader="klf"))
        with self.assertRaisesRegex(
            ValueError, "zoomify.jar.*missing language loader 'klf'"
        ):
            build_manifest(self.spec)
        self.add_neo("klf", files=provider)
        self.assertIn("zoomify", build_manifest(self.spec)["mods"])

    def test_neoforge_other_language_loaders(self):
        self.spec.update(loader="neoforge", loaderVersion="26.3.0.119")
        self.add_archive("data.jar", neo_mod("data", loader="lowcodefml"))
        self.add_archive("other.jar", neo_mod("other", loader="thirdparty"))
        self.assertEqual(list(build_manifest(self.spec)["mods"]), ["data", "other"])

    def test_broken_nested_archive(self):
        jar = self.add_jar("outer.jar", "outer", jars=[{"file": "child.jar"}])
        with zipfile.ZipFile(jar, "a") as z:
            z.writestr("child.jar", b"bad archive")
        with self.assertRaisesRegex(ValueError, "outer.jar!/child.jar"):
            build_manifest(self.spec)

    def test_broken_jarjar_metadata(self):
        self.add_neo("outer", files={"META-INF/jarjar/metadata.json": "{"})
        with self.assertRaisesRegex(ValueError, "outer.jar.*Expecting"):
            build_manifest(self.spec)

    def test_jarjar_incompatible_ranges(self):
        self.add_neo("one", files=jarjar("libmod", "1", "[1]"))
        self.add_neo("two", files=jarjar("libmod", "2", "[2]"))
        with self.assertRaisesRegex(ValueError, "JarJar resolution failed.*libmod"):
            build_manifest(self.spec)

    def test_jarjar_loader_constraints(self):
        self.add_neo("one", '[[dependencies.one]]\nmodId="neoforge"')
        self.spec["loaderDir"] = self.directory.name
        version = self.spec["loaderVersion"]
        loader = Path(self.directory.name, f"neoforge-{version}-universal.jar")
        bundled = jarjar("libmod", "2", "[2,)")
        loader.write_bytes(archive(neo_mod("neoforge", version=version, files=bundled)))
        self.assertEqual(list(build_manifest(self.spec)["mods"]), ["one"])
        self.add_neo("two", files=jarjar("libmod", "1", "[1]"))
        with self.assertRaisesRegex(ValueError, "JarJar resolution failed.*libmod"):
            build_manifest(self.spec)

    def test_neoforge_bootstrap_wrapper(self):
        mixin = '[[mixins]]\nconfig="sodium.json"'
        files = jarjar("sodium", "1", "[1]", mixin, {"sodium.json": "{}"})
        files[BOOTSTRAP] = "example.Bootstrap"
        self.add_neo("sodium", mixin, files=files)
        self.add_neo("consumer", '[[dependencies.consumer]]\nmodId="sodium"')
        self.assertEqual(
            list(build_manifest(self.spec)["mods"]), ["consumer", "sodium"]
        )

    def test_neoforge_bootstrap_ignores_display_id(self):
        files = jarjar("ixeris", "1", "[1]")
        files[BOOTSTRAP] = "example.Bootstrap"
        self.add_neo("ixeris_dummy", files=files)
        self.add_neo("consumer", '[[dependencies.consumer]]\nmodId="ixeris_dummy"')
        with self.assertRaisesRegex(
            ValueError, "missing required dependency 'ixeris_dummy'"
        ):
            build_manifest(self.spec)

    def test_neoforge_embedded_mod_locator(self):
        mixin = '[[mixins]]\nconfig="crash_assistant.json"'
        inner = neo_mod("crash_assistant", mixin, files={"crash_assistant.json": "{}"})
        self.add_neo(
            "crash_assistant",
            mixin,
            files={
                BOOTSTRAP: "example.Bootstrap",
                LOCATOR: "dev.kostromdan.mods.crash_assistant.core_mod.services.CrashAssistantDependencyLocator",
                "META-INF/jarjar/crash_assistant-neoforge.jar": archive(inner),
                "META-INF/jarjar/app.jar": archive({}),
            },
        )
        self.assertIn("crash_assistant", build_manifest(self.spec)["mods"])

    def test_neoforge_embedded_mod_dependencies(self):
        inner = neo_mod(
            "config_manager", '[[dependencies.config_manager]]\nmodId="missing"'
        )
        self.add_neo(
            "config_manager",
            files={
                BOOTSTRAP: "example.Bootstrap",
                LOCATOR: "io.github.thebossmagnus.mods.config_manager.core_mod.services.ConfigManagerDependencyLocator",
                "META-INF/jarjar/config_manager-neoforge.jar": archive(inner),
            },
        )
        with self.assertRaisesRegex(
            ValueError, "missing required dependency 'missing'"
        ):
            build_manifest(self.spec)

    def test_jarjar_mixin_in_unselected_parent(self):
        leaf = jarjar("leaf", "1", "[1]", '[[mixins]]\nconfig="missing.json"')
        self.add_neo("one", files=jarjar("libmod", "1", "[1,3)", files=leaf))
        self.add_neo("two", files=jarjar("libmod", "2", "[2]"))
        with self.assertRaisesRegex(ValueError, "leaf.jar.*missing mixin config"):
            build_manifest(self.spec)

    def test_jarjar_malformed_range(self):
        self.add_neo("one", files=jarjar("libmod", "1", "[2"))
        with self.assertRaisesRegex(
            ValueError, "one.jar: invalid META-INF/jarjar/metadata.json"
        ):
            build_manifest(self.spec)

    def test_invalid_neoforge_version(self):
        self.add_neo("one", version="v1")
        with self.assertRaisesRegex(ValueError, "one.jar: invalid mod ID or version"):
            build_manifest(self.spec)

    def test_jarjar_only_selected_version_is_checked(self):
        deps = '[[dependencies.libmod]]\nmodId="absent"'
        self.add_neo("one", files=jarjar("libmod", "1", "[1,3)", deps))
        self.add_neo("two", files=jarjar("libmod", "2", "[2]"))
        self.add_neo(
            "consumer", '[[dependencies.consumer]]\nmodId="libmod"\nversionRange="[2]"'
        )
        self.assertEqual(
            list(build_manifest(self.spec)["mods"]), ["consumer", "one", "two"]
        )
        self.add_neo(
            "legacy", '[[dependencies.legacy]]\nmodId="libmod"\nversionRange="[1]"'
        )
        with self.assertRaisesRegex(ValueError, "requires 'libmod'.*found 2"):
            build_manifest(self.spec)

    def test_local_build_metadata(self):
        self.add_jar("api.jar", "fabric-api", version="0.170.0+local")
        with self.assertRaisesRegex(ValueError, "non-release version"):
            build_manifest(self.spec)

    def test_missing_version(self):
        self.add_jar("bad.jar", "bad", version="")
        with self.assertRaisesRegex(ValueError, "missing a version"):
            build_manifest(self.spec)

    def test_overlapping_conflicts(self):
        self.add_jar("one.jar", "one", breaks={"two": "<2"}, conflicts={"two": ">=2"})
        self.add_jar("two.jar", "two")
        with self.assertRaisesRegex(ValueError, "incompatible with .*two"):
            build_manifest(self.spec)

    def test_soft_conflict(self):
        self.add_jar("one.jar", "one", conflicts={"two": "*"})
        self.add_jar("two.jar", "two")
        self.assertEqual(list(build_manifest(self.spec)["mods"]), ["one", "two"])

    def test_missing_mixin_config(self):
        self.add_jar(
            "one.jar", "one", mixins=[{"config": "one.json", "environment": "client"}]
        )
        with self.assertRaisesRegex(
            ValueError, "one.jar.*missing mixin config 'one.json'"
        ):
            build_manifest(self.spec)
        self.spec["side"] = "server"
        self.assertIn("one", build_manifest(self.spec)["mods"])

    def test_duplicate_fabric_mixin_config(self):
        for name, side in (("one", "*"), ("two", "client")):
            config = {"config": "common.mixins.json", "environment": side}
            self.add_archive(
                name + ".jar",
                {
                    "fabric.mod.json": fabric_mod(name, mixins=[config]),
                    "common.mixins.json": json.dumps({"package": name + ".mixins"}),
                },
            )
        with self.assertRaisesRegex(
            ValueError, "duplicate mixin config 'common.mixins.json'"
        ):
            build_manifest(self.spec)
        self.spec["side"] = "server"
        self.assertEqual(list(build_manifest(self.spec)["mods"]), ["one", "two"])

    def test_duplicate_neoforge_mixin_config(self):
        mixin = '[[mixins]]\nconfig="shared.json"\n'
        files = {"shared.json": "{}"}
        self.add_neo("one", mixin * 2, files=files)
        nested = jarjar("child", "1", "[1]", mixin + 'requiredMods=["other"]', files)
        self.add_neo("two", files=nested)
        self.assertEqual(list(build_manifest(self.spec)["mods"]), ["one", "two"])
        self.add_neo("other")
        with self.assertRaisesRegex(ValueError, "duplicate mixin config 'shared.json'"):
            build_manifest(self.spec)

    def test_repeated_fabric_mixin_config(self):
        self.add_jar("one.jar", "one", mixins=["same.json", "same.json"])
        with self.assertRaisesRegex(ValueError, "duplicate mixin config 'same.json'"):
            build_manifest(self.spec)

    def test_neoforge_conditional_mixins(self):
        self.add_neo("one", '[[mixins]]\nconfig="one.json"\nrequiredMods=["other"]')
        self.assertIn("one", build_manifest(self.spec)["mods"])
        self.add_neo("other")
        with self.assertRaisesRegex(ValueError, "missing mixin config 'one.json'"):
            build_manifest(self.spec)

    def test_empty_mixin_config(self):
        self.add_archive(
            "broken.jar",
            {
                "fabric.mod.json": fabric_mod("broken", mixins=["empty.json"]),
                "empty.json": json.dumps({"package": "example.mixin", "mixins": []}),
                "example/mixin/sub/GhostMixin.class": b"class",
            },
        )
        with self.assertRaisesRegex(ValueError, "empty mixin config 'empty.json'"):
            build_manifest(self.spec)
        self.spec["noVerify"] = True
        self.assertIn("broken", build_manifest(self.spec)["mods"])

    def test_shared_and_dynamic_mixin_packages(self):
        self.add_archive(
            "shared.jar",
            {
                "fabric.mod.json": fabric_mod(
                    "shared",
                    mixins=[
                        "common.json",
                        "platform.json",
                        "dynamic.json",
                        "unused.json",
                    ],
                ),
                "common.json": json.dumps(
                    {"package": "example.mixin", "client": ["CommonMixin"]}
                ),
                "platform.json": json.dumps({"package": "example.mixin"}),
                "dynamic.json": json.dumps(
                    {"package": "example.dynamic", "plugin": "example.Plugin"}
                ),
                "unused.json": json.dumps({"package": "example.unused"}),
                "example/mixin/CommonMixin.class": b"class",
                "example/dynamic/DynamicMixin.class": b"class",
            },
        )
        self.assertIn("shared", build_manifest(self.spec)["mods"])

    def test_duplicate_filename(self):
        self.add_jar("one/mod.jar", "one")
        self.add_jar("two/mod.jar", "two")
        with self.assertRaisesRegex(ValueError, "duplicate mod filename"):
            build_manifest(self.spec)

    def test_duplicate_id(self):
        self.add_jar("one.jar", "shared")
        self.add_jar("two.jar", "shared")
        with self.assertRaisesRegex(ValueError, "duplicate mod ID"):
            build_manifest(self.spec)


if __name__ == "__main__":
    unittest.main()
