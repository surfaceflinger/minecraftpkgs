# AGENTS.md — minecraftpkgs

Nix-built Minecraft mods, loaders, pack assets, and composable modpacks. Source builds via our `gradle2nix` fork, not prebuilt jars. See `docs/ARCHITECTURE.md` for module boundaries, data flows, and known dragons.

## Readability & Anti-Re-Compression

Optimize for human ownership ("human owns, agent assists"): a stranger should be able to build, run tests, grasp the architecture, and safely edit one component.

- Preserve public flake outputs, modpack module options, manifest/lock JSON schemas, CLI flags, exit codes, and error contracts unless explicitly asked to change them.
- Prefer linear clarity over compressed low-LOC code: unpack dense ternaries, chains, and multi-phase monoliths into named steps with a ~1-2 hop happy path.
- Rule of 3: avoid 1-2 use generic wrappers or flag-driven helpers unless they represent a real domain step, I/O boundary, or encapsulated loader boundary (`lib/modpack/helpers/dependencies.py`, `packages/devel/check-mod-versions/`, `lib/helpers/check-pack-format.jq`, `lib/modpack/helpers/link-server.py`).
- Write self-explanatory code with domain names; add comments only for non-obvious WHY, invariants, or failure modes (never narrate "what" or diff history).
- Keep tests capability-named and focused on one behavior per test without dropping oracle coverage.

## Layout

```
flake.nix                    # nixpkgs-nixos-unstable-small, flake-parts, gradle2nix (nixpkgs follows ours)
builders/mojang.nix          # minecraft-manifests input + client/server jars
builders/<loader>/caches.nix # offline Loom/NFRT cache derivations via linkFarm + loader versions.json
builders/<loader>/build.nix  # loader env builders: buildGradlePackage + cache wiring + --offline + defaults
lib/mkMod.nix                # matrix: auto-discovers packages/mods/* into flat packages + nested legacyPackages
lib/mkPackAsset.nix          # packs: auto-discovers packages/{resourcepacks,datapacks}/* into reproducible zips
lib/mkModpack.nix            # NixOS-style evalModules modpack builder (.mrpack, .zip, .server dir + .zip/.symlinks/run/smokeTest)
lib/helpers/                 # non-Nix package/build helpers (NormalizeJar.java, check-pack-format.jq)
lib/modpack/helpers/         # non-Nix modpack helpers (verify-modpack.py, dependencies.py, link-server.py, smoke-test.py, *.jq)
modules/features/            # reusable modpack feature mixins auto-discovered into modpackModules
packages/mods/<mod>/default.nix  # spec only (versions.<mc>.loaders.<loader>); locks in locks/<loader>-<mc>.lock
packages/loaders/<name>/      # plain versioned loader packages (fabric-loader, neoforge)
packages/{resourcepacks,datapacks}/<name>/  # MC-version table via lib/mkPackAsset.nix
packages/packs/<pack>/       # full composable modpacks (auto-discovered into modpackModules + modpackConfigurations)
scripts/                     # nix-shell maintenance scripts (lock-mod.py, check-updates.py, diff-pack.py, modrinth-utils.py)
docs/DEBT.md               # remaining open debt (Cleanroom 1.12.2, optional loaders, Prism offline launch)
tests/                     # flake checks and regression tests (see tests/*.py and tests/*.nix)
```

New files must be `git add -N` before nix sees them (flake requires tracked files).

## Mod packaging conventions

- Single loader: `versions."<mc>".loaders.<loader> = { ... };`.
- Multiple loaders: one `versions."<mc>" = { common = ...; loaders = { ... }; };` block. Use `common` only for values shared by every loader; differing `version`/`src` stays per loader.
- Loader fields in this order: `withLoomCache`/`withNeoFormCache`/`withNeoGradleCache`/`withStonecutter`, `gradleFlags`, `gradleBuildFlags`, `gradleInstallFlags`, `overrides`, `patches`, `postPatch`, `postConfigureExtra`, `jarDir`, `excludeJars`, `postInstall`.
- Put multi-line source edits in a checked-in patch applied with `patches = [ ./patches/<loader>.patch ];` (or `common.patch` for universal builds); use `postPatch` only for commands that cannot be a patch. Lock runs also honor `patches`.
- Access shared helpers (`loaders`, `caches`, `builderHelpers`, `gradleJdk8`/`gradleJdk21`/`gradleJdk25`, `gradle_*`) via `scope` function arguments rather than `../` relative imports.
- Use `tag =` for upstream tags. Use `rev =` with a commit SHA only when the required source has no useful tag, and append `# <version or ref>: <reason>` to the `rev` line. Tags do not need a comment.
- The builders' default `postInstall` (`builders/common.nix`) copies `${jarDir}/*.jar` (default `build/libs`) except `*-sources.jar`, `*-javadoc.jar`, `*-raw.jar`, plus any patterns in `excludeJars`. Use `jarDir` and `excludeJars` instead of repeating `postInstall`; override `postInstall` only for non-standard layouts or explicit filenames.
- Write `sed` patterns with single quotes unless they contain a single quote. Escape dots in version strings. Anchor whole-line patterns with `^...$` or `^[[:space:]]*...` when the file format allows it.
- Package-specific workarounds (patches, artifact overrides, helper files) live under `packages/mods/<mod>/`; builders expose only generic hooks.
- Prebuilt jars (no usable source) set `prebuilt = { src = fetchurl { ... }; name = "..."; };` on the loader; `builders/prebuilt.nix` installs that file. Keep source builds as the default and declare the upstream license (All Rights Reserved is `free = false`).
- Universal / multi-jar shared builds (`controlify`, `cubes-without-borders`, `lambdynamiclights`, `main-menu-credits`, `mixintrace-reborn`, `rrls`, `zoomify`) declare `versions."<mc>".shared = { loader = "..."; jar = "..."; ... };` (or per-loader `loaders.<l>.jar` when jar names differ, as in `controlify`). `lib/mkMod.nix` builds the shared derivation once and exposes `prebuilt` wrappers with the same `lockTarget` and `lockInfo`. The lock belongs to `shared.loader`.
- AmbientSounds builds both loaders from source via CreativeMD's public parent harnesses (`CreativeMD/FabricMods` and `CreativeMD/ForgeMods`) combined with `AmbientSounds` and `CreativeCore` submodules (details in `docs/devel/CreativeCore.md`).
- Crash Assistant builds both loaders from source in two stages (`app-common-config` branch -> `26.2` branch with `buildMinecraftVersion = "26.2"`); packages remain unfree (details in `docs/devel/CrashAssistant.md`).
- e4mc's `rererewrite` branch builds both loaders from source against MC 1.20.2 (`buildMinecraftVersion = "1.20.2"`); NeoForge overrides `DownloadManifestFileLogic` in `architectury-loom` to read cached mappings and copies `gradle-maven-repo` writable (details in `docs/devel/e4mc.md`).
- Entity Model Features and Entity Texture Features build both loaders from source with the Essential version chain and shared `essential-loom` cache setup (details in `docs/devel/EMF.md`). Entity Culling composes `tr7zw/EntityCulling` with `tr7zw/ProcessedModTemplate` offline via `gradle-compose.jar` and builds both loaders from source (unfree).
- VanillaGradle (`org.spongepowered.gradle.vanilla`, e.g. `ecologics`): seed `$GRADLE_USER_HOME/caches/VanillaGradle/v2/` with `manifests/versions/<mc>.json`, a `manifests/manifest.json` whose `sha1` matches that file, and `jars/net/minecraft/{client,server}_b-bundled/<mc>/*`; exclude `org.osgi`/`biz.aQute.bnd` on NeoForge if Forge's log4j `.module` metadata leaks into the flat repo.
- Unimined (`rrls`): seed `$GRADLE_USER_HOME/caches/unimined/` with `manifest.json`, `net/minecraft/minecraft/<mc>/{version.json,minecraft-<mc>-{client,server}.jar}`, and the Fabric API POM when mapped.
- `builders/fabric/build.nix` and `builders/neoforge/build.nix` accept `buildMinecraftVersion` for mods compiled against an older MC but shipped for 26.3; `builders/fabric/caches.nix` seeds the Mojang `client_mappings`/`server_mappings` text for obfuscated versions.
- Cubes Without Borders builds one universal jar from `:26.3:build`; one common build is referenced by both `prebuilt` loaders.
- Dynamic FPS lives on Codeberg (`stable/26.3.0` branch), so use `fetchgit`; the Fabric and NeoForge platforms build separately.
- Architectury multiloader builds (Better Advancements, Better Clouds) use per-loader source stripping and shadow/root tasks; details in `docs/devel/Architectury.md`.
- `common.postInstall` is only for identical loader output rules that `jarDir`/`excludeJars` cannot express (e.g. `scalablelux` `*-all.jar`).
- Every mod and pack asset sets a mod-level `common.license` from `lib.licenses`; loaders set `meta.license` directly. Sodium defines PolyForm Shield inline because nixpkgs lacks it. Do not add unfree allowances or predicates to the flake: unfree packages (Argentum, the CC BY-NC-SA Matcha packs) are declared in `meta.license` and users must allow them explicitly. Local verification needs `NIXPKGS_ALLOW_UNFREE=1 nix flake check --no-build --impure`.
- Every mod sets `common.purpose` to the side(s) it functionally supports. AppleSkin synchronizes saturation and exhaustion from the server on both loaders. No Chat Restrictions and AmbientSounds stay client despite their manifests. Builders map this to `meta.purpose`.

Justified differences: `withLoomCache`/`withNeoFormCache` follow the build plugin, per-loader `version`/`src` when upstream sources differ, upstream subproject names and version suffixes, and non-`build/libs` output paths.

## Decisions (do not relitigate without new evidence)

- Build mods from source with `github:surfaceflinger/gradle2nix` (our fork). Do NOT use the `fabric2nix` fork; it is stale (Oct 2024, Gradle 8.10) and upstream has moved on.
- No Kotlin fork of the tool. Pass `minecraftVersion` explicitly from the env table instead of extracting it via a patched plugin.
- Nested `version.loader.mod` access via `legacyPackages.<system>` (e.g. `nix build .#"26.3".fabric.sodium`), alongside flat `<mod>-<loader>-<mc_slug>` names in `packages.<system>` (`sodium-fabric-26_3`) so `nix flake check` stays valid.
- `packages/mods/<mod>/default.nix` is an auto-discovered spec (`versions.<mc>.loaders.<loader>`, optional `common` at mod or MC level), not a derivation; defaults for JDK/Gradle/postInstall live in each loader builder (`builders/<loader>/build.nix`). One `gradle.lock` checked in per (mod x loader x mc) under `locks/<loader>-<mc_slug>.lock`.
- Builders always pass `--offline`, copy caches (`cp -rL`/`chmod -R u+w`, never symlinks because 1970 mtimes trigger re-downloads and Loom writes lock/hash files next to store files), and default `postInstall` to copying `build/libs/*.jar` minus sources/javadoc/raw jars.
- `packages/devel/mkGradleJdk.nix` (instantiated as `gradleJdk{8,21,25}.nix`) exposes the JDK's real `lib/openjdk` home (release, `jmods`, `lib/jrt-fs.jar`) so Gradle toolchain discovery and ReplayMod's remap plugin work, and appends `JAVA_VERSION` when nixpkgs omits it. All derivations under `packages/devel/` and `packages/loaders/` are auto-discovered into `scope` and `packages`.
- `packages/devel/gradle_9_4` pins Gradle 9.4.0 for EMF's preprocessor; `gradle_9` (9.9.x) rejects cross-project configuration resolution from tasks.
- Loaders (`packages/loaders/*`) are plain versioned packages, no env matrix. Fabric API is a mod (goes through `mkMod`), not loader infra.
- Resourcepacks/datapacks get an MC-version-only table (`mkPackAsset`), no loader axis, no lock, no build. They do cut per-MC releases (pack_format bumps), and output `$out/share/minecraft/{resourcepacks,datapacks}/<pname>-<version>.zip` (source zips are unpacked and repacked for reproducibility).
- Packs (`packages/packs/<name>/default.nix`) and feature mixins (`modules/features/<name>.nix`) are composable NixOS-style modules (`lib.evalModules` via `lib/mkModpack.nix`). Exposed as `modpackModules.<name>` (also passed via `specialArgs` for named imports), `lib.mkModpack`, `legacyPackages.<system>.modpackConfigurations.<name>` (`.mrpack`, `.zip`, `.server` + `.extendModules`, no bare `.client`), and flat `packages.<system>.<name>-{mrpack,zip,server}`. `.mrpack` fetches the loader outside Nix (`lib.warn`); `.zip` and `.server` require `loaderPackage` to bundle source-built loader jars. See `docs/USAGE.md` for user-facing options and `lib/modpack/` for assembly.
- `nix-fabric` is dead (last push Oct 2024, static 1.21-era snapshot). Its URL/hashes live in our own `builders/fabric/versions.json`. No extra flake input for MC jars.
- Mojang version metadata comes from the non-flake `minecraftManifests` input (`surfaceflinger/minecraft-manifests`), pinned by `flake.lock`; update with `nix flake update minecraftManifests`. Piston CDN manifest URLs are not immutable.

## gradle2nix fork knowledge

- Tool has two phases: `gradle2nix` CLI (impure, needs network) writes `gradle.lock` by sniffing resolved artifacts via an injected version-matched plugin shim; `buildGradlePackage` replays the build offline against a prefetched Maven repo.
- Versioned plugin names (`plugin-gradle81.jar`, `...G81`, `gradle-api-81`) are minimum-version floors (`>= 8.1` in `app/src/dist/share/init.gradle`), not ceilings. Do not rename.
- Proven: tool builds on Gradle 8.14.7 and locks Gradle 7.5 through 9.x. No `plugin/gradle90` shim needed.
- JDK matrix: Gradle 8.x runs on Java 8-24 only; Java 25 needs Gradle 9.1+. Fabric Loom 1.19 requires JDK 25 to run. Ornithe example pins Gradle 7.5.1. Cleanroom template pins Gradle 9.8.1.
- Our fork's `nix/init.gradle` carries two generic extras: skip redirecting `file://` repos (toolchain caches) and reproducible archive flags. Keep them loader-agnostic; anything naming "loom" belongs in minecraftpkgs.
- Mods' Gradle must match the wrapper's major line: pin `gradle_8`/`gradle_9` per env (nixpkgs), never the default `pkgs.gradle`. Loom 1.17+ plugins declare `org.gradle.plugin.api-version` 9.5+ and fail variant resolution on Gradle 8.
- Drop unrelated loader subprojects via `postPatch` (e.g. sodium's `include("neoforge")`): the recipe builds one loader, and other loaders' subprojects can break configuration under our Gradle.
- `--refresh-dependencies` is mandatory during lock generation (`DependencyExtractor` only captures `ExternalResourceRead*` operations; skipping it omits already-cached modules from `gradle.lock`).
- Our fork (`a61d3d3+`) sets 30s JVM HTTP connect/read timeouts (prevents infinite hangs on Ploceus `URL.openStream()`), accepts repeatable/comma-separated `-t`/`--task` args, registers `AbstractArchiveTask` via `.configureEach`, and symlinks artifacts in `build-maven-repo.nix`.

## NeoForge / NeoFormRuntime (NFRT) knowledge

- `builders/neoforge/caches.nix` derives `client.jar`, `server.jar`, and all OS-allowed libraries directly from `builders/mojang.nix` (`mc.manifest.libraries`) via pure `builtins.fetchurl` + `builtins.fromJSON` (no IFD); never hand-add `libraries.minecraft.net` jars.
- NFRT downloads outside Gradle (`java.net.http.HttpClient`), so offline builds copy `neoformArtifacts` (`cp -rL` + `chmod -R u+w`) to `$GRADLE_USER_HOME/caches/neoformruntime/artifacts` and pass `-PneoForge.neoFormRuntime.launcherManifestUrl=file://${neoformArtifacts}/minecraft_launcher_manifest.json`.
- `neo-loom` (ScalableLux's NeoForge port) does not pass `--launcher-meta-uri` to NFRT; the package supplies `overrides` that compile NFRT's default URL to the cached `file://` manifest (`packages/mods/scalablelux/nfrt-overrides.nix`; details in `docs/devel/NFRT.md`).
- NeoGradle 7.1 `userdev` (No Chat Reports/Restrictions) has its own Minecraft cache outside Gradle: seed `$GRADLE_USER_HOME/caches/minecraft` and each project's `.gradle/caches/minecraft` with the version manifest, per-version JSON and client/server jars, then disable `cacheVersionExecutable*` (they always download). Opt in with `withNeoGradleCache = true`; details in `docs/devel/NeoGradle.md`. MDG/NFRT mods do not need it.
- `withNeoGradleCache` limits Vineflower to four threads to fit NeoGradle's 4 GiB heap. If patching or recompilation fails, check `steps/decompile/outputs.jar` for embedded `OutOfMemoryError` traces (see `docs/devel/NeoGradle.md`).
- Toolchain paths must be comma-separated (`-Porg.gradle.java.installations.paths=${gradleJdk21},${gradleJdk25}`) with `-Porg.gradle.java.installations.auto-detect=false`.
- NeoForge loader runs `:neoforge:setup` (`gradleBuildFlags`) before `:neoforge:universalJar` and `:neoforge:installerJar` (`gradleInstallFlags`) with `--no-configuration-cache` and `patches/offline-library-collector.patch` (resolves Mojang vs NeoForged library URLs against `$neoformArtifacts` offline).
- Multi-loader NeoForge mods (e.g. Sodium) set `withLoomCache = true` when the root build still evaluates Loom metadata, while stripping the other loader subproject in `postPatch`.
- Multi-loader Fabric mods whose `:Common` subproject uses ModDevGradle/NFRT (e.g. `ferrite-core`) set `withNeoFormCache = true` in `builders/fabric/build.nix`, which mirrors `withLoomCache` by copying `neoformArtifacts`, wiring `launcherManifestUrl`, and passing JDK 21/25 toolchain paths (`scripts/lock-mod.py` automatically forwards and realizes these flags).
- `withNeoFormCache` sets `CI=true` in `builders/common.nix` so ModDevGradle skips Vineflower decompilation/recompilation (its 4 GiB heap OOMs on high-core hosts) and applies binary patches instead. If an offline build then misses no-recomp artifacts, re-lock that mod with `CI=true` (or override `CI = ""` if the mod genuinely needs recompilation).
- Stonecutter multi-loader mods (e.g. `yacl`): passing `Set active project to <ver>` and `assemble` in the same Gradle invocation triggers an implicit dependency error between `stonecutterMerge` and `stonecutterGenerate`, and keeping the other loader in `settings.gradle.kts` evaluates Loom during `--refresh-dependencies`. Switch once during setup, capture the small switched diff (`src/` + `versions/current`) as a checked-in patch, and strip the other loader from `settings.gradle.kts` so `scripts/lock-mod.py` and offline Nix builds stay clean.
- Stonecutter 0.9 central-script builds (Animatica 0.9.8 + ModStitch) switch inside the normal task graph instead: make `build` depend on `stonecutterMerge` and put every non-Stonecutter task after it with `mustRunAfter`. `scripts/lock-mod.py` needs no change; details in `docs/devel/Stonecutter.md`.
- BetterGrassify removes Fletching Table from `buildSrc` and pins its `modrinth()` lookups to `maven.modrinth` coordinates. Keep the three client mixins in `bettergrass.mixins.json` explicit because that plugin normally generates the list.
- Better Block Entities strips the other loader from `settings.gradle.kts`, builds `:<loader>:build` with `-Pbuild.release`, and copies the mod jar from root `build/mod`; the NeoForge build also sets `withLoomCache` because `:common` applies Loom.
- Stonecutter 0.10 + gradle2nix: the tool's reproducibility init runs at `projectsLoaded`, realizes Stonecutter root tasks too early and throws `Flags for ':' are not initialized`; set `withStonecutter = true` so the builder rewrites that init to `projectsEvaluated`. Pin the project's Gradle (`gradle_9_7`) because the Kotlin DSL stdlib is a buildscript dependency and must match the lock's Gradle. Details in `docs/devel/Stonecutter.md`.

## Fuzs multiloader conventions

Forge Config API Port uses Fuzs's convention plugins; details in `docs/devel/Fuzs.md`.

- `project.libs` points at the moving `fuzs.sharedcatalogs:sharedcatalogs` snapshot. Pin it to a release-era catalog (`26.3-v4`/`26.3-v5` for FCAP 26.3.1) so old tags keep resolving; later catalogs use FML 12.0.17, where `ModConfig.Type.SERVER` is `SYNCED`.
- The settings plugin's `version providers.gradleProperty("project.plugins")` is rejected by Gradle 9.9; pin `version "1.1-SNAPSHOT"` on the active line.
- The conventions request Eclipse Temurin; Gradle probes `java.vendor` (nixpkgs reports `N/A`), so a package-local init script must rewrite `java.toolchain.vendor`. Changing the `release` file's `IMPLEMENTOR` does not affect the probe.
- Restrict `project.platforms` to `Common`, both `Common-*Api` modules and the target loader; including `Forge` evaluates ForgeGradle. Fabric builds still need `withNeoFormCache` for the Common NeoForm modules.

## Legacy Minecraft via ploceus (modern Loom)

Argentum-style projects target old MC (1.8.9) with **upstream Loom + ploceus**, not ornithe-loom. Cache lives in `caches/fabric-loom` but needs its own inputs, all in `builders/ploceus/`:

- `ornithe-gen2_versions_manifest.json` from `https://ornithemc.net/mc-versions/gen2/version_manifest.json`
- `<ver>/ornithe-gen2_minecraft_info.json` (the `manifest/` json) and `<ver>/minecraft-details.json` (the `version/` json) — they differ: details has `libraries` as strings, info as objects, and Loom needs the object form
- `<ver>/library-upgrades.json` = `{"gen2": [names]}` derived from `meta.ornithemc.net/v3/versions/gen2/libraries/<ver>`
- `osl-base-versions.json` = `{"gen2": {oslVersion: {module: version}}}` derived from `meta.ornithemc.net/v3/versions/gen2/osl/<oslVersion>`
- `<ver>/calamus-gen2-intermediary-v2.tiny` from `net.ornithemc:calamus-intermediary-gen2`
- `<ver>/osl-versions.json` has no single endpoint (aggregates per-module lookups) so it is vendored under `builders/ploceus/osl-versions/`

Ploceus treats caches older than a day as stale and re-fetches, falling back to the cache when the download fails, so copies must be fresh (`cp -rL` refreshes mtimes).

## Loom cache knowledge (Fabric)

- MC 26.x is unobfuscated (no `client_mappings` in Mojang manifest, no `intermediary` on Fabric maven). Loom 1.19 needs no mappings download.
- Observed offline input set (from a real Loom 1.19 + 26.3 cache): `mojang_versions_manifest.json`, `<ver>/minecraft-client.jar`, `<ver>/minecraft-server.jar`, `<ver>/mojang_minecraft_info.json`, plus per-mod `fabric-api/fabric-api-<fapi-ver>.pom` when the build maps FAPI module versions through loom (e.g. sodium). Everything under `minecraftMaven/` and the processed jars are Loom outputs, regenerated offline.
- `builders/fabric/caches.nix` auto-includes all `versions.json` `fabricApi` POMs matching `+<mc>`; Loom reads the exact POM for `fabricApi.module(...)` and ignores unused ones. The cached 26.3 POM is `0.166.2+26.3`; bump the build property and re-lock instead of adding another cache entry when compatible.
- `builders/common.nix` copies `loomDependencies` into `$GRADLE_USER_HOME/caches/fabric-loom` with `cp -rL` and `chmod -R u+w` during `postConfigure`.
- `versions.json` per loader only pins loader-specific extras (`fabricApi` POMs for mods mapping module versions through Loom, `intermediary`, `calamus`, `osl`); Mojang manifests, client/server jars, and `libraries` live centrally in `builders/mojang.nix`.
- Ornithe caches touch an empty `<ver>/calamus-v2.nest` file because Ornithe Loom checks existence and tries downloading if absent even though calamus ships no nests.

## Target environments

- **Fabric 26.3:** Gradle 9.x, Loom 1.17/1.19, JDK 25 (`fabric-api`, `sodium` verified offline).
- **NeoForge 26.3:** Gradle 9.x, ModDevGradle / NFRT or NeoGradle 7.1 userdev (`withNeoGradleCache`), JDK 21 + 25 toolchains (`neoforge` loader and `sodium` verified offline).
- **OrnitheMC / Ploceus 1.8.9:** `ornithe-loom` on Gradle 7.6.6 / JDK 17 (`ornithe-example-mod`), and `ploceus` + Loom 1.17 on Gradle 9.x / JDK 25 (`argentum`, OSL `0.22.0`), all verified offline.
- **CleanroomMC 1.12.2:** CleanroomGradle (modern ForgeGradle rewrite), Gradle 9.8.1, JDK 17+ to run while targeting Java 8 bytecode. Template needs `tokens.properties` stubbed for lock runs. Unknown whether its MC/MCP artifacts ride Maven (lock covers it) or need a cache layer like Loom. See `docs/DEBT.md`.

## Scripts

Prefer the `nix-shell` scripts in `scripts/` over composing manual commands:

- `./scripts/lock-mod.py <mod> <mc> <loader> [--gradle-wrapper <ver>] [--clean-home]`: builds `lockInfo` to realize the source, patches, toolchains and `gradle2nix`. The CLI runs on JDK 25 and passes the target JDK and Gradle version to the project. It works under `~/.cache/minecraftpkgs-lock/`, validates the artifact map, replaces the build's lock atomically and runs `git add -N`. Pass `--clean-home` when an offline build misses transitive artifacts already cached in `~/.gradle` (e.g. Architectury Loom's `forge/transformed-dependencies-v1`).
- `./scripts/check-updates.py [mc-version]`: compares evaluated flake packages (default `26.3`) against latest Modrinth versions.
- `./scripts/modrinth-utils.py <mod|sides|source|body|versions|collection|search|url> ...`: queries the Modrinth API (v2 projects/versions, v3 collections) for metadata, supported sides, source URLs, descriptions, versions, collections, and URL resolution.

## Workflow

- Before committing, run `nix fmt` (runs `deadnix`, `statix`, `nixfmt`, `ruff`, `gofmt`, `google-java-format`, `taplo`, and `prettier` via `treefmt-nix`) and `NIXPKGS_ALLOW_UNFREE=1 nix flake check --impure`; review the diff and rebuild affected packages.
- Commit messages follow `<scope>: <summary>` (lowercase imperative, no trailing period, 72-column wrapped body; see `CONTRIBUTING.md`): omit `packages/` for anything under `packages/` (`mods/sodium: 0.9.4+26.3 -> 0.9.5+26.3`, `mods/ferrite-core: init at 9.0.0`, `packs/nat: ...`, `devel/mk-servers-dat: ...`), use the repo-relative path without extension for everything else (`lib/helpers/NormalizeJar: rewrite`, `builders/common: ...`, `scripts/lock-mod: ...`, `docs/ARCHITECTURE: ...`, `flake: update lock`).
- Long builds/downloads: run in background, never poll.
- Never run two Loom lock runs for the same MC version in parallel (`~/.gradle/caches/fabric-loom/<ver>/` races and corrupts split jars); parallelize across different MC versions instead.
- Keep temp lock workspaces under `~/.cache/` (not `/tmp`, which is a small 2G tmpfs that fills up on `fabric-api`), and preserve `~/.gradle` and `/nix/store` caches.
- If Loom throws `ClosedFileSystemException` in `MinecraftJarSplitter`, run `<wrapper>/gradle --stop` and clear `~/.gradle/caches/fabric-loom/.*.lock` plus split jars (`minecraft-{client-only,common,extracted_server}.jar`).
- Loom 1.17.19 (`argentum`) has a `HashMap` ordering bug in `layeredMappingFactories` sensitive to project path hash; if locking fails with `Could not find loom:mappings:layered+hash...`, retry from a different directory name.
- Use `--max-jobs 4` (or `--max-jobs 2` on slow connections) if `libraries.minecraft.net` resets connections during parallel Nix fetches.
- Connection issues: run one lock/build at a time, and pass `-Djava.net.preferIPv4Stack=true` to Gradle/Loom (`scripts/lock-mod.py` sets this by default) since IPv6 to `maven.fabricmc.net` / Cloudflare edges can fail or time out. If an existing Gradle daemon was started without IPv4, stop daemons (`gradle --stop`) and set `JAVA_TOOL_OPTIONS="-Djava.net.preferIPv4Stack=true"` so the daemon JVM itself uses IPv4.
- Lock runs share cached Gradle distributions in `~/.gradle/wrapper/dists`. The default wrapper matches the sandbox Gradle, including package-specific pins. Avoid `--gradle-home` with nixpkgs Gradle (`ClassNotFoundException: WrapUtil`).
- Verify with real builds (`nix build`, lock runs against example mods), not reasoning.
- Never push; the human pushes.
- Keep it simple: smallest complete diff, no abstraction for later, `shortcut:` comments for known limits.
