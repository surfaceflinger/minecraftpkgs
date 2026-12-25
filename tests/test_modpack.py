#!/usr/bin/env nix-shell
#!nix-shell -i python3 -p python3
"""Plain-English tests for lib/modpack/helpers/verify-modpack.py.

Each test builds a tiny fake modpack out of fake mod jars in a temp folder, runs the
real verifier on it, and checks either that the expected mods were accepted or that
verification failed with a clear error message.
"""

import io
import json
import runpy
import sys
import tempfile
import unittest
import zipfile
from pathlib import Path

# Support both direct runs from any CWD and Nix sandbox runs where lib/ is symlinked into $PWD.
_candidate_root = Path(__file__).resolve().parent.parent
REPO_ROOT = _candidate_root if (_candidate_root / "lib").is_dir() else Path.cwd()
HELPERS_DIR = REPO_ROOT / "lib/modpack/helpers"

sys.path.insert(0, str(HELPERS_DIR))
verify_pack = runpy.run_path(str(HELPERS_DIR / "verify-modpack.py"))["build_manifest"]

BOOTSTRAP_SERVICE = (
    "META-INF/services/net.neoforged.neoforgespi.earlywindow.GraphicsBootstrapper"
)
DEPENDENCY_LOCATOR_SERVICE = (
    "META-INF/services/net.neoforged.neoforgespi.locating.IDependencyLocator"
)
LANGUAGE_LOADER_SERVICE = (
    "META-INF/services/net.neoforged.neoforgespi.language.IModLanguageLoader"
)


def zip_bytes(files):
    """Zip a {path: contents} mapping into bytes, just like a .jar file on disk."""
    buffer = io.BytesIO()
    with zipfile.ZipFile(buffer, "w") as archive:
        for name, contents in files.items():
            archive.writestr(name, contents)
    return buffer.getvalue()


class FakePack:
    """A tiny modpack under construction, so tests read as `pack.add_...` then `verify_pack`."""

    def __init__(self):
        self.temp_dir = tempfile.TemporaryDirectory()
        self.root = Path(self.temp_dir.name)
        self.config = {
            "name": "test",
            "version": "1",
            "minecraftVersion": "26.3",
            "loader": "fabric",
            "loaderVersion": "0.20.1",
            "side": "client",
            "packages": [],
            "assets": {},
        }

    def add_zip_file(self, relative_path, contents):
        path = self.root / relative_path
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_bytes(contents)
        return path

    def track_package(self, path, **metadata):
        entry = {"dir": str(path), "license": "MIT", "free": True, **metadata}
        self.config["packages"].append(entry)
        return entry

    def add_fabric_mod(
        self,
        mod_id,
        filename=None,
        *,
        version="1",
        depends=None,
        breaks=None,
        conflicts=None,
        provides=None,
        environment=None,
        mixins=None,
        jars=None,
        extra_metadata=None,
        extra_files=None,
    ):
        metadata = {"schemaVersion": 1, "id": mod_id, "version": version}
        optional_fields = {
            "depends": depends,
            "breaks": breaks,
            "conflicts": conflicts,
            "provides": provides,
            "environment": environment,
            "mixins": mixins,
            "jars": jars,
        }
        for key, value in optional_fields.items():
            if value is not None:
                metadata[key] = value
        if extra_metadata is not None:
            metadata.update(extra_metadata)

        jar_files = {"fabric.mod.json": json.dumps(metadata), **(extra_files or {})}
        name = filename or f"{mod_id}.jar"
        return self.track_package(self.add_zip_file(name, zip_bytes(jar_files)))

    def add_neoforge_mod(
        self,
        mod_id,
        filename=None,
        *,
        version="1",
        loader="javafml",
        dependencies_toml="",
        files=None,
    ):
        self.config.update(loader="neoforge", loaderVersion="26.3.0.119")
        mods_toml = (
            f'modLoader="{loader}"\nlicense="MIT"\n'
            f'[[mods]]\nmodId="{mod_id}"\nversion="{version}"\n{dependencies_toml}'
        )
        jar_files = {"META-INF/neoforge.mods.toml": mods_toml, **(files or {})}
        name = filename or f"{mod_id}.jar"
        return self.track_package(self.add_zip_file(name, zip_bytes(jar_files)))

    def add_nested_fabric_mod(
        self, child_id, filename="host.jar", child_file="child.jar", **child_options
    ):
        """Bundle a nested Fabric jar (`child_file`) inside a host Fabric mod."""
        self.add_fabric_mod(
            "host",
            filename=filename,
            jars=[{"file": child_file}],
            extra_files={
                child_file: zip_bytes(
                    {"fabric.mod.json": fabric_mod_json(child_id, **child_options)}
                )
            },
        )

    def add_datapack(self, filename):
        path = self.add_zip_file(filename, zip_bytes({"pack.mcmeta": "{}"}))
        self.config["assets"].setdefault("datapacks", []).append(
            {"dir": str(path), "version": "1", "license": "MIT", "free": True}
        )
        return path

    def write_overrides_file(self, overrides_for_mods):
        path = self.root / "fabric_loader_dependencies.json"
        path.write_text(json.dumps({"version": 1, "overrides": overrides_for_mods}))
        self.config["overrides"] = str(path)
        return path


def fabric_mod_json(mod_id, version="1", **fields):
    metadata = {"schemaVersion": 1, "id": mod_id, "version": version}
    metadata.update({k: v for k, v in fields.items() if v is not None})
    return json.dumps(metadata)


def bundled_jarjar_library(
    mod_id, version, allowed_range, toml_extra="", extra_files=None
):
    """Build a JarJar entry + nested jar for a NeoForge mod that bundles a library."""
    inner_path = f"META-INF/jarjar/{mod_id}.jar"
    entry = {
        "identifier": {"group": "org.example", "artifact": mod_id},
        "version": {"range": allowed_range, "artifactVersion": version},
        "path": inner_path,
        "isObfuscated": False,
    }
    inner_jar = neoforge_jar_files(
        mod_id, version=version, toml_extra=toml_extra, files=extra_files
    )
    return {
        "META-INF/jarjar/metadata.json": json.dumps({"jars": [entry]}),
        inner_path: zip_bytes(inner_jar),
    }


def neoforge_jar_files(
    mod_id, version="1", loader="javafml", toml_extra="", files=None
):
    mods_toml = (
        f'modLoader="{loader}"\nlicense="MIT"\n'
        f'[[mods]]\nmodId="{mod_id}"\nversion="{version}"\n{toml_extra}'
    )
    return {"META-INF/neoforge.mods.toml": mods_toml, **(files or {})}


class PackTestCase(unittest.TestCase):
    def setUp(self):
        self.pack = FakePack()
        self.addCleanup(self.pack.temp_dir.cleanup)

    def assert_accepts_mods(self, *expected_ids):
        """Assert verification passes and produces exactly these top-level mod IDs (in any order)."""
        manifest = verify_pack(self.pack.config)
        self.assertEqual(sorted(manifest["mods"]), sorted(expected_ids))

    def assert_accepts_and_includes(self, mod_id):
        """Assert verification passes and this mod ID is present in the manifest."""
        self.assertIn(mod_id, verify_pack(self.pack.config)["mods"])

    def assert_rejected_with(self, *message_parts):
        """Assert verification raises ValueError containing every given substring."""
        try:
            verify_pack(self.pack.config)
        except ValueError as error:
            message = str(error)
            for part in message_parts:
                self.assertIn(
                    part, message, f"Expected error mentioning {part!r}, got: {message}"
                )
        else:
            self.fail(
                f"Expected pack to be rejected with {message_parts}, but it passed."
            )


class FabricResolutionTests(PackTestCase):
    def test_accepts_fabric_semver_wildcards_ranges_and_prerelease_rules(self):
        cases = [
            ("26.3.0.0", ">=26.3 <26.3.0.1", True),
            ("26.3.0.1+build", "26.3.0.x", True),
            ("26.3.0.1.5", "~26.3.0.1.4", True),
            ("26.3.0.1-rc.1", ">=26.3.0.1", False),
            ("26.3.0", ">=26.3.0.1", False),
            ("26.3", "~26", False),
            ("26.3", ">=26.3 || >=99", False),
            ("0.7.1+beta.1+26.3-fabric", ">=0.7.0", True),
        ]
        depends = {"minecraft": "26.3", "java": ">=25", "fabricloader": "0.20.1"}
        breaks = {}
        for index, (version, predicate, should_match) in enumerate(cases):
            dep_id = f"dep{index}"
            self.pack.add_fabric_mod(dep_id, version=version)
            if should_match:
                depends[dep_id] = predicate
            else:
                breaks[dep_id] = predicate
        self.pack.add_fabric_mod("consumer", depends=depends, breaks=breaks)

        # What this checks: Fabric semver rules for wildcards (26.3.0.x), ~, ||, pre-releases (-rc.1), and build metadata (+fabric).
        # Why it is important: Fabric Loader applies these exact rules before allowing the game to start.
        # What it prevents: Packs passing our checks but failing Fabric's "Incompatible mods found!" screen.
        self.assert_accepts_and_includes("consumer")

    def test_rejects_server_only_mod_in_client_pack(self):
        self.pack.add_fabric_mod(
            "dedicated", filename="server.jar", environment="SERVER"
        )

        # What this checks: Server-only mods (`environment="SERVER"`) are rejected in client packs.
        # Why it is important: Server-only mods call server classes that don't exist on clients.
        # What it prevents: Client packs crashing immediately on startup.
        self.assert_rejected_with("server-only")

    def test_nested_client_only_library_satisfies_client_dependency(self):
        self.pack.add_nested_fabric_mod(
            "child", environment="client", provides=["alias"]
        )
        self.pack.add_fabric_mod("consumer", depends={"alias": "*"})

        # What this checks: A client-only nested library's alias satisfies dependencies on the client.
        # Why it is important: Bundled libraries live inside another mod's jar and often provide alias IDs.
        # What it prevents: False missing-dependency errors for bundled client libraries.
        self.assert_accepts_mods("consumer", "host")

    def test_nested_client_only_library_is_unavailable_on_server(self):
        self.pack.add_nested_fabric_mod(
            "child", environment="client", provides=["alias"]
        )
        self.pack.add_fabric_mod("consumer", depends={"alias": "*"})
        self.pack.config["side"] = "server"

        # What this checks: A client-only nested library is NOT available to dependencies on a server.
        # Why it is important: Fabric doesn't load client-only nested jars on dedicated servers.
        # What it prevents: Servers crashing on libraries that are only bundled for the client.
        self.assert_rejected_with("alias", "missing")

    def test_ignores_unactivated_nested_jar_with_missing_deps_and_mixins(self):
        self.pack.add_nested_fabric_mod(
            "child", depends={"missing": "*"}, mixins=["missing.json"]
        )

        # What this checks: Unused bundled nested jars are ignored even if they reference missing mods or mixins.
        # Why it is important: Mods bundle optional compat jars that only load if another mod is installed.
        # What it prevents: Failing verification over optional bundled jars Fabric would never activate.
        self.assert_accepts_mods("host")

    def test_checks_dependencies_once_nested_jar_is_activated(self):
        self.pack.add_nested_fabric_mod(
            "child", depends={"missing": "*"}, mixins=["missing.json"]
        )
        self.pack.add_fabric_mod("consumer", depends={"child": "*"})

        # What this checks: Once a mod depends on a nested jar, its missing dependencies ARE checked.
        # Why it is important: Depending on a nested jar activates it, so its own dependencies must be met.
        # What it prevents: Crashes from activating a nested mod with unmet dependencies.
        self.assert_rejected_with("missing", "missing")

    def test_deduplicates_identical_nested_jars_across_different_paths(self):
        identical_child = zip_bytes(
            {"fabric.mod.json": fabric_mod_json("child", mixins=["missing.json"])}
        )
        for host_name in ("one", "two"):
            inner_name = f"{host_name}-child.jar"
            self.pack.add_fabric_mod(
                host_name,
                jars=[{"file": inner_name}],
                extra_files={inner_name: identical_child},
            )

        # What this checks: Identical nested jars inside two different host jars are deduplicated, not flagged as duplicate mods.
        # Why it is important: Fabric deduplicates identical nested bytes by hash, so both hosts share one child.
        # What it prevents: False "duplicate mod" errors when two mods bundle the exact same library.
        self.assert_rejected_with("missing mixin config 'missing.json'")

    def test_requires_mod_id_and_alias_constraints_to_match_same_candidate(self):
        self.pack.add_fabric_mod("libmod", provides=["alias"])
        self.pack.add_nested_fabric_mod("libmod", version="2", provides=["alias"])
        self.pack.add_fabric_mod("consumer", depends={"alias": "<2", "libmod": ">=2"})

        # What this checks: Constraints on a mod ID and its alias must be satisfied by the SAME candidate.
        # Why it is important: `libmod` and `alias` refer to the same mod, not independent packages.
        # What it prevents: Accepting contradictory version requirements on one logical mod.
        self.assert_rejected_with("incompatible")

    def test_fabric_dependency_overrides_can_remove_missing_dependency(self):
        self.pack.add_fabric_mod("consumer", depends={"absent": "*"})
        self.pack.write_overrides_file(
            {
                "consumer": {
                    "-depends": {"absent": "*"},
                    "+depends": {"minecraft": "26.3"},
                }
            }
        )

        # What this checks: `fabric_loader_dependencies.json` overrides remove and add dependencies the way Fabric Loader does.
        # Why it is important: Pack authors fix broken mod metadata using these overrides, and the loader honors them.
        # What it prevents: False missing-dependency errors for deps explicitly removed by overrides.
        self.assert_accepts_and_includes("consumer")

    def test_fabric_dependency_overrides_enforce_added_requirements(self):
        self.pack.add_fabric_mod("consumer", depends={"absent": "*"})
        self.pack.write_overrides_file(
            {
                "consumer": {
                    "-depends": {"absent": "*"},
                    "+depends": {"minecraft": ">=99"},
                }
            }
        )

        # What this checks: Overrides that ADD an impossible requirement (minecraft >=99) are still enforced.
        # Why it is important: Overrides can break a pack just as easily as fix one.
        # What it prevents: Broken dependency overrides slipping past verification.
        self.assert_rejected_with("minecraft")

    def test_enforces_requires_field_in_schema_zero_metadata(self):
        old_jar_files = {
            "fabric.mod.json": json.dumps(
                {"id": "legacy", "version": "1", "requires": {"absent": "*"}}
            )
        }
        old_path = self.pack.add_zip_file("old.jar", zip_bytes(old_jar_files))
        self.pack.track_package(old_path)

        # What this checks: Old schema-0 `fabric.mod.json` (no `schemaVersion` field) uses `requires` for hard dependencies.
        # Why it is important: Fabric Loader still reads schema-0 `requires` as mandatory dependencies.
        # What it prevents: Missing dependencies of older mods going unnoticed.
        self.assert_rejected_with("absent", "missing")

    def test_rejects_unknown_future_fabric_schema_version(self):
        self.pack.add_fabric_mod(
            "future", filename="new.jar", extra_metadata={"schemaVersion": 2}
        )

        # What this checks: Unknown future `fabric.mod.json` schema versions are rejected.
        # Why it is important: Guessing an unknown metadata format risks silently ignoring dependency rules.
        # What it prevents: Silently mis-parsing dependencies from unsupported metadata schemas.
        self.assert_rejected_with("newer schema version")

    def test_ignore_missing_excuses_absent_fabric_dependency(self):
        self.pack.add_fabric_mod("consumer", depends={"other": ">=2"})
        self.pack.config["ignoreMissing"] = ["other"]

        # What this checks: `ignoreMissing` allows a listed dependency to be absent from the pack.
        # Why it is important: Pack authors sometimes leave a mod for the player to install manually.
        # What it prevents: Blocking intentionally omitted external dependencies.
        self.assert_accepts_mods("consumer")

    def test_ignore_missing_still_rejects_wrong_version_when_installed(self):
        self.pack.add_fabric_mod("consumer", depends={"other": ">=2"})
        self.pack.config["ignoreMissing"] = ["other"]
        self.pack.add_fabric_mod("other", version="1")

        # What this checks: `ignoreMissing` does NOT excuse wrong versions when that mod IS present.
        # Why it is important: An incompatible version of an installed mod still fails at startup.
        # What it prevents: Version conflicts slipping past `ignoreMissing`.
        self.assert_rejected_with("wrong version")

    def test_selects_compatible_nested_version_over_incompatible_top_level(self):
        self.pack.add_fabric_mod("two", depends={"dep": ">=2"})
        self.pack.add_fabric_mod("dep", version="1")
        self.pack.add_nested_fabric_mod("dep", version="2")

        # What this checks: Fabric picks the nested v2 candidate of `dep` when a mod needs `>=2`.
        # Why it is important: Multiple versions can exist (top-level + nested), and the resolver picks a compatible one.
        # What it prevents: False conflicts when one of the available candidates does satisfy the consumer.
        self.assert_accepts_mods("dep", "host", "two")

    def test_rejects_irreconcilable_version_constraints_on_same_mod(self):
        self.pack.add_fabric_mod("two", depends={"dep": ">=2"})
        self.pack.add_fabric_mod("dep", version="1")
        self.pack.add_nested_fabric_mod("dep", version="2")
        self.pack.add_fabric_mod("one", depends={"dep": "<2"})

        # What this checks: Requiring both `>=2` and `<2` on the same mod ID is rejected.
        # Why it is important: Only one version of `dep` can be loaded at runtime.
        # What it prevents: Irreconcilable version requirements reaching players.
        self.assert_rejected_with("incompatible")

    def test_rejects_hard_fabric_breaks_incompatibility(self):
        self.pack.add_fabric_mod("one", breaks={"two": "<2"})
        self.pack.add_fabric_mod("two")

        # What this checks: A `breaks` rule matching an installed mod's version is enforced.
        # Why it is important: `breaks` in Fabric is a hard incompatibility that stops the game from starting.
        # What it prevents: Packing mods known to break each other.
        self.assert_rejected_with("incompatible with", "two")

    def test_allows_soft_fabric_conflicts_without_blocking(self):
        self.pack.add_fabric_mod("one", conflicts={"two": "*"})
        self.pack.add_fabric_mod("two")

        # What this checks: Soft `conflicts` entries (not `breaks`) do not hard-block a pack on their own.
        # Why it is important: Fabric treats `conflicts` differently from hard `breaks` rules.
        # What it prevents: Rejecting combinations Fabric Loader allows to start.
        self.assert_accepts_mods("one", "two")


class NeoForgeResolutionTests(PackTestCase):
    def test_accepts_neoforge_maven_version_ranges_and_qualifiers(self):
        cases = [
            (
                "range with prerelease lower bound",
                "26.3.0.119",
                "[26.3.0.23-beta,26.3.0.120)",
                True,
            ),
            ("union of two ranges", "26.3.0.119", "(,1],[26.3.0.119,)", True),
            (
                "exclusive upper bound excludes version",
                "26.3.0.119",
                "[26.3.0.118,26.3.0.119)",
                False,
            ),
            (
                "open lower bound excludes newer version",
                "26.3.0.119",
                "[26.3.0.120,)",
                False,
            ),
            ("future major version does not match", "26.3.0.119", "[99.0,)", False),
            ("tilde range", "26.3", "~26.3", True),
            ("Final qualifier", "1.2.3.Final", "[1.2,2)", True),
            ("release qualifier", "1.0.0", "[1.0-release]", True),
        ]
        dependencies_toml = ""
        for index, (_label, installed_version, predicate, should_match) in enumerate(
            cases
        ):
            dep_id = f"dep{index}"
            self.pack.add_neoforge_mod(dep_id, version=installed_version)
            rule_type = "required" if should_match else "incompatible"
            dependencies_toml += (
                f'[[dependencies.consumer]]\nmodId="{dep_id}"\n'
                f'type="{rule_type}"\nversionRange="{predicate}"\n'
            )
        self.pack.add_neoforge_mod("consumer", dependencies_toml=dependencies_toml)

        # What this checks: NeoForge version ranges use Maven rules (unions, brackets, qualifiers like "Final").
        # Why it is important: Maven rules differ from semver; using semver logic rejects valid NeoForge ranges.
        # What it prevents: False "incompatible dependency" errors on valid NeoForge mod combinations.
        self.assert_accepts_and_includes("consumer")

    def test_neoforge_dependencies_are_required_even_with_legacy_mandatory_false(self):
        self.pack.add_neoforge_mod(
            "example",
            dependencies_toml='[[dependencies.example]]\nmodId="other"\nmandatory=false',
        )

        # What this checks: NeoForge dependencies are required by default (legacy Forge `mandatory=false` isn't NeoForge's `type=optional`).
        # Why it is important: NeoForge uses `type=`, not `mandatory=`, so it still enforces this dependency.
        # What it prevents: Assuming a dependency is optional on NeoForge when the loader requires it.
        self.assert_rejected_with("missing required dependency 'other'")

    def test_ignore_missing_excuses_absent_neoforge_dependency(self):
        self.pack.add_neoforge_mod(
            "example",
            dependencies_toml='[[dependencies.example]]\nmodId="other"\nmandatory=false',
        )
        self.pack.config["ignoreMissing"] = ["other"]

        # What this checks: Adding a missing NeoForge dependency to `ignoreMissing` lets it be skipped.
        # Why it is important: Confirms `ignoreMissing` works as an explicit opt-out.
        # What it prevents: Broken `ignoreMissing` exemptions.
        self.assert_accepts_and_includes("example")

    def test_allows_absent_optional_neoforge_dependency(self):
        self.pack.add_neoforge_mod(
            "consumer",
            dependencies_toml='[[dependencies.consumer]]\nmodId="other"\ntype="optional"\nversionRange="[2,)"',
        )

        # What this checks: An optional NeoForge dependency can be missing.
        # Why it is important: Optional dependencies only enhance compatibility when present.
        # What it prevents: False errors on optional integrations that aren't installed.
        self.assert_accepts_and_includes("consumer")

    def test_enforces_version_range_when_optional_neoforge_dependency_is_installed(
        self,
    ):
        self.pack.add_neoforge_mod(
            "consumer",
            dependencies_toml='[[dependencies.consumer]]\nmodId="other"\ntype="optional"\nversionRange="[2,)"',
        )
        self.pack.config["ignoreMissing"] = ["other"]
        self.pack.add_neoforge_mod("other", version="1")

        # What this checks: When an optional NeoForge dependency IS installed, its version range IS enforced.
        # Why it is important: NeoForge checks version ranges of optional dependencies if they exist.
        # What it prevents: Running with an incompatible version of an optional companion mod.
        self.assert_rejected_with("requires 'other'")

    def test_rejects_legacy_forge_jar_in_neoforge_pack(self):
        self.pack.config["loader"] = "neoforge"
        legacy_path = self.pack.add_zip_file(
            "forge.jar",
            zip_bytes({"META-INF/mods.toml": '[[mods]]\nmodId="legacy"\nversion="1"'}),
        )
        self.pack.track_package(legacy_path)

        # What this checks: Legacy Forge jars (`META-INF/mods.toml` without `neoforge.mods.toml`) fail on NeoForge.
        # Why it is important: NeoForge doesn't load old Forge `mods.toml` metadata.
        # What it prevents: Mixing old Forge mods into a NeoForge pack.
        self.assert_rejected_with("forge.jar", "neoforge")

    def test_accepts_legacy_forge_jar_in_forge_pack(self):
        self.pack.config["loader"] = "forge"
        legacy_path = self.pack.add_zip_file(
            "forge.jar",
            zip_bytes({"META-INF/mods.toml": '[[mods]]\nmodId="legacy"\nversion="1"'}),
        )
        self.pack.track_package(legacy_path)

        # What this checks: Legacy Forge jars are accepted when `loader` is `forge`.
        # Why it is important: Legacy Forge packs legitimately use `META-INF/mods.toml`.
        # What it prevents: False rejection of valid legacy Forge packs.
        self.assert_accepts_mods("legacy")

    def test_ignores_server_only_neoforge_incompatibility_on_client(self):
        self.pack.config["ignoreMissing"] = ["minecraft"]
        self.pack.add_neoforge_mod(
            "both",
            dependencies_toml=(
                '[[dependencies.both]]\nmodId="minecraft"\n'
                'side="SERVER"\ntype="incompatible"\nversionRange="[26.3,)"\n'
            ),
            files={"fabric.mod.json": fabric_mod_json("fabricmod")},
        )

        # What this checks: A server-only incompatibility rule does not apply on a client pack.
        # Why it is important: NeoForge dependency rules can be restricted to one physical side (`side="SERVER"`).
        # What it prevents: False incompatibility errors on client packs from server-only rules.
        self.assert_accepts_mods("both")

    def test_enforces_server_only_neoforge_incompatibility_on_server(self):
        self.pack.config["ignoreMissing"] = ["minecraft"]
        self.pack.add_neoforge_mod(
            "both",
            dependencies_toml=(
                '[[dependencies.both]]\nmodId="minecraft"\n'
                'side="SERVER"\ntype="incompatible"\nversionRange="[26.3,)"\n'
            ),
            files={"fabric.mod.json": fabric_mod_json("fabricmod")},
        )
        self.pack.config["side"] = "server"

        # What this checks: A server-only incompatibility IS enforced on a server pack.
        # Why it is important: Server-side incompatibilities prevent dedicated servers from starting.
        # What it prevents: Broken server packs with active side-specific conflicts.
        self.assert_rejected_with("incompatible with 'minecraft'")

    def test_rejects_lowercase_neoforge_dependency_ordering_and_side_enums(self):
        for field, expected_part in [
            ('ordering="after"', "ordering=after"),
            ('side="client"', "side=client"),
        ]:
            with self.subTest(field=field):
                self.setUp()
                self.pack.add_neoforge_mod(
                    "one",
                    dependencies_toml=f'[[dependencies.one]]\nmodId="minecraft"\n{field}',
                )

                # What this checks: Lowercase `ordering` or `side` values in neoforge.mods.toml dependencies are rejected
                # (NeoForge expects uppercase AFTER/BEFORE/NONE and CLIENT/SERVER enums).
                # Why it is important: NeoForge's dependency parser is case-sensitive on both enum fields.
                # What it prevents: Dependency metadata passing verification only to fail parsing at startup.
                self.assert_rejected_with("invalid dependency", expected_part)

    def test_requires_klf_language_loader_in_selected_jarjar_candidate(self):
        kotlin_provider = {
            LANGUAGE_LOADER_SERVICE: "dev.nyon.klf.KotlinLanguageLoader\n"
        }
        self.pack.add_neoforge_mod(
            "one",
            files=bundled_jarjar_library(
                "libmod", "1", "[1,3)", extra_files=kotlin_provider
            ),
        )
        self.pack.add_neoforge_mod(
            "two",
            files=bundled_jarjar_library(
                "libmod",
                "2",
                "[2]",
                extra_files={LANGUAGE_LOADER_SERVICE: "other.Loader"},
            ),
        )
        self.pack.add_neoforge_mod("zoomify", loader="klf")

        # What this checks: `modLoader="klf"` needs a `klf` provider in the SELECTED JarJar candidate (v2 has none, v1 is discarded).
        # Why it is important: Only the JarJar-winning version of a bundled library is on the runtime classpath.
        # What it prevents: False passes from language loaders buried in unselected nested jars.
        self.assert_rejected_with("zoomify.jar", "missing language loader 'klf'")

    def test_accepts_top_level_klf_language_loader_provider(self):
        kotlin_provider = {
            LANGUAGE_LOADER_SERVICE: "dev.nyon.klf.KotlinLanguageLoader\n"
        }
        self.pack.add_neoforge_mod("zoomify", loader="klf")
        self.pack.add_neoforge_mod("klf", files=kotlin_provider)

        # What this checks: Installing KotlinLangForge directly satisfies the `klf` requirement.
        # Why it is important: A top-level mod providing the `klf` service loader is visible to all mods.
        # What it prevents: False missing language loader errors when klf is installed.
        self.assert_accepts_and_includes("zoomify")

    def test_rejects_incompatible_jarjar_library_version_ranges(self):
        self.pack.add_neoforge_mod(
            "one", files=bundled_jarjar_library("libmod", "1", "[1]")
        )
        self.pack.add_neoforge_mod(
            "two", files=bundled_jarjar_library("libmod", "2", "[2]")
        )

        # What this checks: Two JarJar bundles requiring incompatible versions of `libmod` conflict.
        # Why it is important: JarJar selects a single library version for the whole runtime.
        # What it prevents: Unresolvable JarJar conflicts causing startup failure.
        self.assert_rejected_with("JarJar resolution failed", "libmod")

    def test_accepts_neoforge_loader_dir_providing_neoforge_and_jarjar_bundle(self):
        self.pack.add_neoforge_mod(
            "one", dependencies_toml='[[dependencies.one]]\nmodId="neoforge"'
        )
        self.pack.config["loaderDir"] = str(self.pack.root)
        version = self.pack.config["loaderVersion"]
        loader_jar = self.pack.root / f"neoforge-{version}-universal.jar"
        neo_forge_bundle = bundled_jarjar_library("libmod", "2", "[2,)")
        loader_jar.write_bytes(
            zip_bytes(
                neoforge_jar_files("neoforge", version=version, files=neo_forge_bundle)
            )
        )

        # What this checks: A bundled NeoForge universal jar in `loaderDir` satisfies `neoforge` dependencies and loads its JarJar metadata cleanly.
        # Why it is important: Bundled server/Prism packs verify against the real NeoForge universal jar instead of a synthetic loader version.
        # What it prevents: False failures when resolving mods against NeoForge's own universal jar and bundled libraries.
        self.assert_accepts_mods("one")

    def test_rejects_jarjar_conflicting_with_neoforge_loader_bundle(self):
        self.pack.add_neoforge_mod(
            "one", dependencies_toml='[[dependencies.one]]\nmodId="neoforge"'
        )
        self.pack.config["loaderDir"] = str(self.pack.root)
        version = self.pack.config["loaderVersion"]
        loader_jar = self.pack.root / f"neoforge-{version}-universal.jar"
        neo_forge_bundle = bundled_jarjar_library("libmod", "2", "[2,)")
        loader_jar.write_bytes(
            zip_bytes(
                neoforge_jar_files("neoforge", version=version, files=neo_forge_bundle)
            )
        )
        self.pack.add_neoforge_mod(
            "two", files=bundled_jarjar_library("libmod", "1", "[1]")
        )

        # What this checks: Bundling `libmod` v1 conflicts with NeoForge's own bundled `libmod` v2.
        # Why it is important: JarJar considers jars inside the loader's universal jar too.
        # What it prevents: Picking a library version incompatible with NeoForge itself.
        self.assert_rejected_with("JarJar resolution failed", "libmod")

    def test_exposes_real_mod_id_from_neoforge_bootstrap_wrapper(self):
        mixin_toml = '[[mixins]]\nconfig="sodium.json"'
        files = bundled_jarjar_library(
            "sodium", "1", "[1]", mixin_toml, {"sodium.json": "{}"}
        )
        files[BOOTSTRAP_SERVICE] = "example.Bootstrap"
        self.pack.add_neoforge_mod("sodium", dependencies_toml=mixin_toml, files=files)
        self.pack.add_neoforge_mod(
            "consumer", dependencies_toml='[[dependencies.consumer]]\nmodId="sodium"'
        )

        # What this checks: Mods with early-window bootstrap hooks (like Sodium) still expose their own mod ID.
        # Why it is important: Wrapper mods with a bootstrap service are still real mods, not just empty launchers.
        # What it prevents: False missing-dependency errors for mods that use a bootstrap wrapper.
        self.assert_accepts_mods("consumer", "sodium")

    def test_ignores_placeholder_display_id_on_neoforge_bootstrap_wrapper(self):
        files = bundled_jarjar_library("ixeris", "1", "[1]")
        files[BOOTSTRAP_SERVICE] = "example.Bootstrap"
        self.pack.add_neoforge_mod("ixeris_dummy", files=files)
        self.pack.add_neoforge_mod(
            "consumer",
            dependencies_toml='[[dependencies.consumer]]\nmodId="ixeris_dummy"',
        )

        # What this checks: When a bootstrap wrapper has an inner JarJar mod, the wrapper's placeholder ID does NOT count as a mod.
        # Why it is important: At runtime the inner mod (`ixeris`) replaces the dummy wrapper (`ixeris_dummy`).
        # What it prevents: A dummy placeholder ID satisfying a real dependency.
        self.assert_rejected_with("missing required dependency 'ixeris_dummy'")

    def test_loads_embedded_mod_from_custom_neoforge_dependency_locator(self):
        mixin_toml = '[[mixins]]\nconfig="crash_assistant.json"'
        inner_jar = zip_bytes(
            neoforge_jar_files(
                "crash_assistant",
                toml_extra=mixin_toml,
                files={"crash_assistant.json": "{}"},
            )
        )
        self.pack.add_neoforge_mod(
            "crash_assistant",
            dependencies_toml=mixin_toml,
            files={
                BOOTSTRAP_SERVICE: "example.Bootstrap",
                DEPENDENCY_LOCATOR_SERVICE: "dev.kostromdan.mods.crash_assistant.core_mod.services.CrashAssistantDependencyLocator",
                "META-INF/jarjar/crash_assistant-neoforge.jar": inner_jar,
                "META-INF/jarjar/app.jar": zip_bytes({}),
            },
        )

        # What this checks: Mods using a custom `IDependencyLocator` (like Crash Assistant) load their real embedded mod.
        # Why it is important: Custom locators extract embedded jars that NeoForge then loads as real mods.
        # What it prevents: Falsely flagging locator-based mods or ignoring their embedded mod's metadata.
        self.assert_accepts_and_includes("crash_assistant")

    def test_verifies_dependencies_of_custom_locator_embedded_mod(self):
        inner_jar = zip_bytes(
            neoforge_jar_files(
                "config_manager",
                toml_extra='[[dependencies.config_manager]]\nmodId="missing"',
            )
        )
        self.pack.add_neoforge_mod(
            "config_manager",
            files={
                BOOTSTRAP_SERVICE: "example.Bootstrap",
                DEPENDENCY_LOCATOR_SERVICE: "io.github.thebossmagnus.mods.config_manager.core_mod.services.ConfigManagerDependencyLocator",
                "META-INF/jarjar/config_manager-neoforge.jar": inner_jar,
            },
        )

        # What this checks: Dependencies of the embedded mod extracted by a custom locator ARE verified.
        # Why it is important: The extracted inner jar is what actually runs, so its dependencies must be present.
        # What it prevents: Embedded mods crashing at runtime on missing dependencies.
        self.assert_rejected_with("missing required dependency 'missing'")

    def test_checks_mixins_of_selected_leaf_inside_unselected_jarjar_parent(self):
        leaf = bundled_jarjar_library(
            "leaf", "1", "[1]", '[[mixins]]\nconfig="missing.json"'
        )
        self.pack.add_neoforge_mod(
            "one",
            files=bundled_jarjar_library("libmod", "1", "[1,3)", extra_files=leaf),
        )
        self.pack.add_neoforge_mod(
            "two", files=bundled_jarjar_library("libmod", "2", "[2]")
        )

        # What this checks: `leaf` inside the losing parent `libmod` v1 is still selected by NeoForge's JarSelector and
        # its missing mixin config fails, while the losing parent `libmod` v1 itself is not checked.
        # Why it is important: NeoForge's JarSelector selects nested library coordinates independently of parent selection.
        # What it prevents: Broken mixin configs inside still-selected nested jars going unchecked.
        self.assert_rejected_with("leaf.jar", "missing mixin config")

    def test_rejects_malformed_jarjar_version_range(self):
        self.pack.add_neoforge_mod(
            "one", files=bundled_jarjar_library("libmod", "1", "[2")
        )

        # What this checks: Malformed JarJar version ranges (`[2` with no closing bracket) are rejected with a clear message.
        # Why it is important: NeoForge's Maven range parser crashes on malformed range strings.
        # What it prevents: Invalid JarJar ranges failing with cryptic exceptions on user machines.
        self.assert_rejected_with("one.jar: invalid META-INF/jarjar/metadata.json")

    def test_rejects_non_numeric_neoforge_mod_version(self):
        self.pack.add_neoforge_mod("one", version="v1")

        # What this checks: Non-semver NeoForge mod versions like `v1` are rejected.
        # Why it is important: NeoForge's version range engine expects comparable semver-like versions.
        # What it prevents: Unparseable versions breaking dependency range checks.
        self.assert_rejected_with("one.jar: invalid mod ID or version")

    def test_ignores_broken_dependencies_in_unselected_jarjar_candidate(self):
        broken_v1_toml = '[[dependencies.libmod]]\nmodId="absent"'
        self.pack.add_neoforge_mod(
            "one", files=bundled_jarjar_library("libmod", "1", "[1,3)", broken_v1_toml)
        )
        self.pack.add_neoforge_mod(
            "two", files=bundled_jarjar_library("libmod", "2", "[2]")
        )
        self.pack.add_neoforge_mod(
            "consumer",
            dependencies_toml='[[dependencies.consumer]]\nmodId="libmod"\nversionRange="[2]"',
        )

        # What this checks: Broken dependencies inside an UNSELECTED JarJar version (v1) are ignored once v2 wins.
        # Why it is important: Losing JarJar candidates are never loaded at runtime, so their dependencies don't matter.
        # What it prevents: False missing-dependency failures from discarded bundled versions.
        self.assert_accepts_mods("consumer", "one", "two")

    def test_rejects_consumer_requiring_unselected_jarjar_version(self):
        broken_v1_toml = '[[dependencies.libmod]]\nmodId="absent"'
        self.pack.add_neoforge_mod(
            "one", files=bundled_jarjar_library("libmod", "1", "[1,3)", broken_v1_toml)
        )
        self.pack.add_neoforge_mod(
            "two", files=bundled_jarjar_library("libmod", "2", "[2]")
        )
        self.pack.add_neoforge_mod(
            "consumer",
            dependencies_toml='[[dependencies.consumer]]\nmodId="libmod"\nversionRange="[2]"',
        )
        self.pack.add_neoforge_mod(
            "legacy",
            dependencies_toml='[[dependencies.legacy]]\nmodId="libmod"\nversionRange="[1]"',
        )

        # What this checks: Adding a consumer requiring `libmod` [1] alongside a [2] requirement causes a conflict.
        # Why it is important: Top-level mod dependencies constrain JarJar's selected library version too.
        # What it prevents: Conflicting library version requirements going undetected.
        self.assert_rejected_with("requires 'libmod'", "found 2")


class MixinValidationTests(PackTestCase):
    def test_rejects_missing_client_mixin_config_on_client(self):
        self.pack.add_fabric_mod(
            "one", mixins=[{"config": "one.json", "environment": "client"}]
        )

        # What this checks: A client mixin config listed in metadata must exist in the jar for client packs.
        # Why it is important: Fabric Mixin fails hard on startup if a declared config file is missing from the jar.
        # What it prevents: Client packs crashing on missing mixin configuration JSON files.
        self.assert_rejected_with("one.jar", "missing mixin config 'one.json'")

    def test_ignores_missing_client_mixin_config_on_server(self):
        self.pack.add_fabric_mod(
            "one", mixins=[{"config": "one.json", "environment": "client"}]
        )
        self.pack.config["side"] = "server"

        # What this checks: Client-only mixin configs are not required to exist on server packs.
        # Why it is important: Server environments never load client-environment mixin configs.
        # What it prevents: False errors on servers due to client-only mixin metadata.
        self.assert_accepts_mods("one")

    def test_rejects_duplicate_fabric_mixin_config_on_active_side(self):
        for mod_id, environment in (("one", "*"), ("two", "client")):
            self.pack.add_fabric_mod(
                mod_id,
                mixins=[{"config": "common.mixins.json", "environment": environment}],
                extra_files={
                    "common.mixins.json": json.dumps({"package": f"{mod_id}.mixins"})
                },
            )

        # What this checks: Two mods declaring the same mixin config name (`common.mixins.json`) on the active side conflict.
        # Why it is important: Fabric Mixin rejects duplicate mixin config names coming from different jars.
        # What it prevents: Startup crashes caused by duplicate mixin config filenames.
        self.assert_rejected_with("duplicate mixin config 'common.mixins.json'")

    def test_allows_side_gated_fabric_mixin_config_when_inactive_on_server(self):
        for mod_id, environment in (("one", "*"), ("two", "client")):
            self.pack.add_fabric_mod(
                mod_id,
                mixins=[{"config": "common.mixins.json", "environment": environment}],
                extra_files={
                    "common.mixins.json": json.dumps({"package": f"{mod_id}.mixins"})
                },
            )
        self.pack.config["side"] = "server"

        # What this checks: On the server side, only one of those configs applies so there is no conflict.
        # Why it is important: Side-gated mixin configs only collide on sides where both are loaded.
        # What it prevents: False duplicate-mixin errors across mutually exclusive environments.
        self.assert_accepts_mods("one", "two")

    def test_allows_repeated_self_mixin_and_inactive_conditional_neoforge_mixin(self):
        mixin_toml = '[[mixins]]\nconfig="shared.json"\n'
        files = {"shared.json": "{}"}
        self.pack.add_neoforge_mod("one", dependencies_toml=mixin_toml * 2, files=files)
        self.pack.add_neoforge_mod(
            "two",
            files=bundled_jarjar_library(
                "child",
                "1",
                "[1]",
                mixin_toml + 'requiredMods=["other"]',
                files,
            ),
        )

        # What this checks: NeoForge permits a mod repeating its own mixin config and conditional configs while their required mod is absent.
        # Why it is important: NeoForge deduplicates mixin configs originating from the same jar and skips inactive conditions.
        # What it prevents: False duplicate-mixin errors on valid NeoForge mods.
        self.assert_accepts_mods("one", "two")

    def test_rejects_duplicate_neoforge_mixin_once_conditional_mod_is_installed(self):
        mixin_toml = '[[mixins]]\nconfig="shared.json"\n'
        files = {"shared.json": "{}"}
        self.pack.add_neoforge_mod("one", dependencies_toml=mixin_toml * 2, files=files)
        self.pack.add_neoforge_mod(
            "two",
            files=bundled_jarjar_library(
                "child",
                "1",
                "[1]",
                mixin_toml + 'requiredMods=["other"]',
                files,
            ),
        )
        self.pack.add_neoforge_mod("other")

        # What this checks: Once `requiredMods=["other"]` activates the second config, two different jars declaring `shared.json` conflict.
        # Why it is important: Two different sources defining the same mixin config filename breaks NeoForge Mixin.
        # What it prevents: Cross-jar mixin filename collisions once conditional mods are installed.
        self.assert_rejected_with("duplicate mixin config 'shared.json'")

    def test_skips_missing_neoforge_conditional_mixin_when_target_mod_absent(self):
        self.pack.add_neoforge_mod(
            "one",
            dependencies_toml='[[mixins]]\nconfig="one.json"\nrequiredMods=["other"]',
        )

        # What this checks: `requiredMods` conditional mixins are skipped when the required mod is not installed.
        # Why it is important: Mods bundle optional mixin configs that only apply alongside other mods.
        # What it prevents: False missing-mixin failures on inactive conditional configs.
        self.assert_accepts_and_includes("one")

    def test_rejects_missing_neoforge_conditional_mixin_when_target_mod_installed(self):
        self.pack.add_neoforge_mod(
            "one",
            dependencies_toml='[[mixins]]\nconfig="one.json"\nrequiredMods=["other"]',
        )
        self.pack.add_neoforge_mod("other")

        # What this checks: Once the required mod IS installed, the conditional mixin file must exist.
        # Why it is important: Activating a conditional mixin config with a missing file crashes on startup.
        # What it prevents: Broken mixin configs activating when optional target mods are present.
        self.assert_rejected_with("missing mixin config 'one.json'")

    def test_rejects_empty_mixin_config_when_package_has_classes(self):
        self.pack.add_fabric_mod(
            "broken",
            mixins=["empty.json"],
            extra_files={
                "empty.json": json.dumps({"package": "example.mixin", "mixins": []}),
                "example/mixin/sub/GhostMixin.class": b"class",
            },
        )

        # What this checks: A static mixin config with `"mixins": []` is flagged as empty (subpackages don't populate it).
        # Why it is important: A static mixin config listing zero classes applies zero mixins, usually a build bug.
        # What it prevents: Shipping mods whose mixins are never applied because of an empty mixin config.
        self.assert_rejected_with("empty mixin config 'empty.json'")

    def test_no_verify_skips_empty_mixin_config_check(self):
        self.pack.add_fabric_mod(
            "broken",
            mixins=["empty.json"],
            extra_files={
                "empty.json": json.dumps({"package": "example.mixin", "mixins": []}),
                "example/mixin/sub/GhostMixin.class": b"class",
            },
        )
        self.pack.config["noVerify"] = True

        # What this checks: `noVerify` skips empty-mixin checks.
        # Why it is important: Explicitly disabling verification should skip static content checks consistently.
        # What it prevents: `noVerify` still failing builds it is supposed to let through.
        self.assert_accepts_and_includes("broken")

    def test_allows_shared_plugin_and_unused_mixin_packages(self):
        self.pack.add_fabric_mod(
            "shared",
            mixins=["common.json", "platform.json", "dynamic.json", "unused.json"],
            extra_files={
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

        # What this checks: Configs sharing a package, having a `plugin`, or being secondary don't trigger false empty-mixin errors.
        # Why it is important: Mixin plugins and shared packages legitimately generate or reference mixins dynamically.
        # What it prevents: False "empty mixin config" errors on dynamic mods.
        self.assert_accepts_and_includes("shared")


class ManifestAndAssetTests(PackTestCase):
    def test_rejects_fabric_jar_in_neoforge_pack(self):
        self.pack.add_fabric_mod("fabricmod", filename="wrong.jar")
        self.pack.config.update(loader="neoforge", loaderVersion="26.3.0.119")

        # What this checks: A Fabric jar placed in a NeoForge pack is rejected.
        # Why it is important: Fabric mods cannot load on NeoForge.
        # What it prevents: Accidentally mixing mods from the wrong loader into a pack.
        self.assert_rejected_with("wrong.jar", "neoforge")

    def test_no_verify_still_records_unfree_mods_in_manifest(self):
        self.pack.add_fabric_mod("fabricmod", filename="wrong.jar")
        self.pack.config.update(
            loader="neoforge", loaderVersion="26.3.0.119", noVerify=True
        )
        self.pack.config["packages"][0].update(license="unfree", free=False)

        # What this checks: Disabling dependency checks still records unfree mods in the license audit.
        # Why it is important: Users rely on the manifest to know which mods have non-free licenses.
        # What it prevents: Silently hiding unfree mods when dependency verification is turned off.
        self.assertEqual(verify_pack(self.pack.config)["unfreeMods"], ["wrong.jar"])

    def test_reports_inner_path_for_corrupt_nested_fabric_jar(self):
        host = self.pack.add_fabric_mod("outer", jars=[{"file": "child.jar"}])
        with zipfile.ZipFile(host["dir"], "a") as jar:
            jar.writestr("child.jar", b"bad archive")

        # What this checks: Corrupt nested jars are reported with their full inner path (`outer.jar!/child.jar`).
        # Why it is important: Without the inner path, a corrupt nested jar is nearly impossible to locate.
        # What it prevents: Cryptic unhelpful errors for broken embedded libraries.
        self.assert_rejected_with("outer.jar!/child.jar")

    def test_reports_invalid_jarjar_metadata_json(self):
        self.pack.add_neoforge_mod(
            "outer", files={"META-INF/jarjar/metadata.json": "{"}
        )

        # What this checks: Invalid JSON in JarJar `metadata.json` is caught and named.
        # Why it is important: NeoForge crashes on malformed JarJar metadata during startup.
        # What it prevents: Broken JarJar metadata reaching users.
        self.assert_rejected_with("outer.jar", "Expecting")

    def test_rejects_datapack_without_zip_extension(self):
        self.pack.add_datapack("valid.zip")
        self.pack.add_datapack("source")

        # What this checks: Datapack files without a `.zip` extension are rejected.
        # Why it is important: Minecraft's datapack scanner ignores files that don't end in `.zip`.
        # What it prevents: Datapacks shipping in a format the game silently refuses to load.
        self.assert_rejected_with("expected a .zip file", "source")

    def test_unknown_asset_license_marks_manifest_free_null(self):
        self.pack.add_datapack("world.zip")
        self.pack.config["assets"]["datapacks"][0].update(license="unknown", free=None)

        # What this checks: Unknown asset license sets manifest `free` to null (unknown).
        # Why it is important: Consumers need to know when license freedom cannot be confirmed.
        # What it prevents: Falsely marking packs with unverified asset licenses as free.
        self.assertIsNone(verify_pack(self.pack.config)["free"])

    def test_unfree_asset_license_marks_manifest_unfree_and_lists_asset(self):
        self.pack.add_datapack("world.zip")
        self.pack.config["assets"]["datapacks"][0].update(
            license="CC-BY-NC-SA-4.0", free=False
        )
        manifest = verify_pack(self.pack.config)

        # What this checks: A non-free asset sets `free` to false and names the offending asset under `unfreeAssets`.
        # Why it is important: A pack containing any non-free asset is not freely redistributable as a whole.
        # What it prevents: Marking packs with non-commercial asset restrictions as free or hiding which asset caused it.
        self.assertFalse(manifest["free"])
        self.assertEqual(manifest["unfreeAssets"], ["datapacks/world.zip"])

    def test_rejects_local_development_mod_version(self):
        self.pack.add_fabric_mod("fabric-api", version="0.170.0+local")

        # What this checks: Fabric API's `+local` development version is rejected as not a real release.
        # Why it is important: `+local` is produced by local Gradle builds, so players can't download that version from Modrinth/Maven.
        # What it prevents: Shipping packs that depend on unpublished local Fabric API builds.
        self.assert_rejected_with("non-release version")

    def test_rejects_mod_with_empty_version(self):
        self.pack.add_fabric_mod("bad", version="")

        # What this checks: Mods declaring an empty version string are rejected.
        # Why it is important: An empty version cannot be checked against dependency ranges.
        # What it prevents: Unversioned mods silently skipping version checks.
        self.assert_rejected_with("missing a version")

    def test_rejects_duplicate_mod_filename_across_directories(self):
        self.pack.add_fabric_mod("one", filename="one/mod.jar")
        self.pack.add_fabric_mod("two", filename="two/mod.jar")

        # What this checks: Two mods with the same filename (`mod.jar`) from different directories are rejected.
        # Why it is important: Both would be installed to `mods/mod.jar` and one would overwrite the other.
        # What it prevents: Silent file collisions overwriting mods in the installed pack.
        self.assert_rejected_with("duplicate mod filename")

    def test_rejects_duplicate_top_level_mod_id(self):
        self.pack.add_fabric_mod(
            "one", filename="one.jar", extra_metadata={"id": "shared"}
        )
        self.pack.add_fabric_mod(
            "two", filename="two.jar", extra_metadata={"id": "shared"}
        )

        # What this checks: Two top-level mods with the same mod ID are rejected.
        # Why it is important: Neither Fabric nor NeoForge can load two distinct mods with the same ID.
        # What it prevents: Duplicate mod ID errors on startup.
        self.assert_rejected_with("duplicate mod ID")


if __name__ == "__main__":
    unittest.main()
