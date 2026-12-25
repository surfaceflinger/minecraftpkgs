# Architecture

`minecraftpkgs` builds Minecraft mods, mod loaders, resourcepacks, datapacks, and composable modpacks offline with Nix. Source-built mods use our [`gradle2nix`](https://github.com/surfaceflinger/gradle2nix) fork and pinned Gradle lockfiles instead of prebuilt upstream jars whenever source is available.

## Layered Dependency Map

Dependencies flow strictly top to bottom with no cycles:

```text
flake.nix (flake-parts wiring, auto-discovery, treefmt, public outputs)
  |-- builders/mojang.nix                      (pure Mojang manifests + client/server jars)
  |-- builders/{fabric,neoforge,ornithe,ploceus}/caches.nix   (offline linkFarm caches)
  |-- builders/common.nix                      (mkModBuild: buildGradlePackage + --offline + cache copy)
  |-- builders/{fabric,neoforge,ornithe,ploceus}/build.nix    (loader defaults over mkModBuild)
  |-- builders/prebuilt.nix                    (wrapper for prebuilt-only jars)
  |
  |-- packages/devel/*                         (gradleJdk{8,21,25}, gradle_{7,9_4,9_7}, check-mod-versions,
  |                                             global-datapacks, mk-servers-dat)
  |-- packages/loaders/*                       (fabric-loader, neoforge + server-runtime.nix)
  |
  |-- lib/mkMod.nix          <-- packages/mods/*
  |-- lib/mkPackAsset.nix    <-- packages/{resourcepacks,datapacks}/*
  |     `-- lib/helpers/check-pack-format.jq
  |
  |-- lib/mkModpack.nix      <-- modules/features/*, packages/packs/*
        |-- lib/modpack/module.nix             (NixOS module options, servers.dat, options.txt/iris defaults)
        |-- lib/modpack/assets.nix             (spec JSON -> verify-modpack.py -> manifest + payload)
        |     |-- lib/modpack/files.nix        (path checks, format inference, file/options rendering)
        |     |-- lib/modpack/helpers/verify-modpack.py
        |     `-- lib/modpack/helpers/dependencies.py  --> packages/devel/check-mod-versions/
        |-- lib/modpack/mrpack.nix             (.mrpack archive + autoVersion content hash)
        |-- lib/modpack/prism.nix              (Prism .zip + instance.cfg + helpers/{fabric,neoforge}.jq)
        `-- lib/modpack/server.nix             (.server dir + .zip + .symlinks + .run + .smokeTest)
              |-- lib/modpack/helpers/link-server.py
              `-- lib/modpack/helpers/smoke-test.py
```

`lib/` and `lib/modpack/` contain only `.nix` files. Internal non-Nix build and runtime tools live under `lib/helpers/` and `lib/modpack/helpers/`. Maintainer CLI tools live under `scripts/` (all Python 3 with `nix-shell` shebangs).

## Core Data Flows

### 1. Offline Mod Build

1. `lib/mkMod.nix` auto-discovers every directory in `packages/mods/<mod>/` and evaluates its `default.nix` spec.
2. For each `(minecraftVersion, loader)`, `lib/mkMod.nix` merges `globalCommon // mcCommon // loaderCfg` and chooses one of three paths:
   - **Independent source build**: calls `builders/<loader>/build.nix` -> `builders/common.nix:mkModBuild`.
   - **Shared universal/multi-jar build** (`versions.<mc>.shared`): builds the shared derivation once under `shared.loader` and exposes `prebuiltBuilder` wrappers per loader sharing `passthru.lockTarget` and `passthru.lockInfo`.
   - **Prebuilt binary** (`prebuilt = { src, name }`): installs the fetched jar via `builders/prebuilt.nix` without `lockInfo`.
3. `builders/common.nix` runs `buildGradlePackage` with `--offline`, copies Loom/NeoForm caches into `$GRADLE_USER_HOME` as writable files (fresh mtimes, never symlinks), injects any `licenseFiles` with pinned timestamps, and optionally runs `lib/helpers/NormalizeJar.java` for deterministic archives.
4. `lib/mkMod.nix` exposes each build twice: flat (`packages.<system>.<mod>-<loader>-<mc_slug>`) and nested (`legacyPackages.<system>."<mc>".<loader>.<mod>`).

### 2. Gradle Lock Generation

`./scripts/lock-mod.py <mod> <mc> <loader>` builds the package's `passthru.lockInfo` JSON, copies the pinned source into `~/.cache/minecraftpkgs-lock/`, applies `patches` and `postPatch`, runs `gradle2nix` with JDK 25 for the CLI and the recipe's target JDK/Gradle wrapper, validates the resulting lock JSON (coordinates, URLs, 32-byte SHA-256 digests), atomically writes the lockfile, and registers it with `git add -N`.

### 3. Modpack Composition, Verification, and Export

1. `lib/mkModpack.nix` evaluates user and built-in modules via `lib.evalModules` against `lib/modpack/module.nix`.
2. `resolveLoader` validates `loaderVersion` against `loaderPackage` (and NeoForge's target `minecraftVersion`).
3. `selectSide` filters `mods`, `datapacks` (evaluating `datapackRequirements` against auto-injected `global-datapacks`), and `files` lazily per physical side (`client` vs `server`), so evaluating `.server` never forces `clientMods`.
4. `lib/modpack/assets.nix` renders files through `lib/modpack/files.nix`, writes a verification spec JSON, and runs `lib/modpack/helpers/verify-modpack.py` to produce two outputs: `$out` (manifest JSON with versions, SHA-256 hashes, and license audit) and `$payload` (the verified directory tree).
5. `lib/modpack/mrpack.nix`, `lib/modpack/prism.nix`, and `lib/modpack/server.nix` package that verified `$payload` into `.mrpack`, Prism `.zip`, and `.server` (plus `.zip`, `.symlinks`, `.run`, and `.smokeTest`).

## Core Invariants

- **Offline reproducibility**: All Gradle builds run `--offline`; archives use `lib/mkReproZip.nix` (fixed `@315532800` timestamps, `LC_ALL=C` entry sort, `zip -X`) or `lib/helpers/NormalizeJar.java`.
- **Writable copied caches**: Loom, Ornithe, Ploceus, NeoForm, and NeoGradle caches are copied (`cp -rL` + `chmod -R u+w`), never symlinked, because 1970 store mtimes trigger staleness re-downloads and loaders write lock/hash files alongside inputs.
- **No silent unfree overrides**: Unfree licenses remain declared in `meta.license`; the flake never sets `allowUnfree = true`.
- **Single verified payload**: Every file in `.mrpack`, `.zip`, and `.server` passes through `verify-modpack.py`. `files.nix` rejects reserved directories (`mods/`, `datapacks/`, `resourcepacks/`, `shaderpacks/`, and server `loader/` / `.minecraftpkgs-links.json`).
- **Crash-safe server linking**: `lib/modpack/helpers/link-server.py` persists both active and previous link generations in `.minecraftpkgs-links.json` before mutating symlinks, refuses symlinked parent directories, and preserves local user files.

## Complex Boundaries (Encapsulated Subsystems)

These subsystems encapsulate loader internals or tricky invariants behind narrow interfaces. Treat them as cohesive boundaries rather than spreading their rules into callers:

- **Loader verification facade** (`lib/modpack/helpers/dependencies.py` + `packages/devel/check-mod-versions/{FabricCheck.java,NeoForgeCheck.java}`): Callers invoke only `Mod`, `scan_jar`, and `verify`. All Fabric discovery internals, NeoForge JarJar selection, custom `IDependencyLocator` unwrapping, early-window bootstrap wrapper handling, and empty-mixin-package checks stay behind this boundary.
- **Pack format validator** (`lib/helpers/check-pack-format.jq`): Encodes Mojang's `pack.mcmeta` compatibility rules (`pack_format`, `supported_formats`, `min_format`, `max_format`) against `version.json`. Guarded by unit cases in `tests/pack-assets.nix`.
- **Server link state machine** (`lib/modpack/helpers/link-server.py`): Two-phase atomic symlink refresh and recovery. Guarded by `tests/test_maintenance.py` and `tests/test_server.py`.

## Known Dragons & Failure Modes

1. **Deferred client `options.txt` dict contract**: `lib/modpack/files.nix` returns a store path for every file except client `options.txt` with `settings`, where it returns `{ settings, clientJar }` so `verify-modpack.py` can read `world_version` from `clientJar` and expand multi-zip resource pack IDs at build time.
2. **`check-mod-versions` lockfile coupling**: `packages/devel/check-mod-versions/default.nix` fetches Gson, Maven Artifact, JarJarMetadata, JarJarSelector, Guava, and SLF4J directly by coordinate from `packages/loaders/neoforge/gradle.lock`. Bumping NeoForge may require updating those 6 version coordinates in `check-mod-versions/default.nix`.
3. **`FabricCheck.java` package-private hijack**: Lives in `package net.fabricmc.loader.impl.discovery;` to call package-private `ModDiscoverer` and `ModResolver`, constructs `new Knot(side)` solely to initialize static side state, and redirects `System.out` to `System.err` so logs never corrupt stdout JSON.
4. **Hardcoded NeoForge custom dependency locators**: `EMBEDDED_MODS` in `lib/modpack/helpers/dependencies.py` maps Crash Assistant and Config Manager `IDependencyLocator` classes to their fixed inner jars because those mods bypass `META-INF/jarjar/metadata.json`.
5. **Hardcoded NFRT `binarypatcher` fatjar**: `builders/neoforge/caches.nix` pins `binarypatcher-4.0.17-fatjar.jar` because ModDevGradle omits `:fatjar` when `CI=true` (injected by `builders/common.nix` when `withNeoFormCache = true`) skips Vineflower decompilation.
6. **Hardcoded `ForgeWrapper` artifact**: `lib/modpack/prism.nix` embeds a Prism Launcher `ForgeWrapper` Maven URL/SHA1 in `patches/net.neoforged.json`.
7. **Manual `continuity` option merge in `functionally-optimized`**: `packages/packs/functionally-optimized/default.nix` inspects `options.mods` and `options.clientMods` via `option.type.merge` over filtered definitions to compute `extraResourcePacks` without causing infinite recursion.
8. **Custom flake output warning**: `nix flake check` prints `warning: unknown flake output 'modpackModules'`. This is expected for custom top-level module collections (the same behavior as `homeManagerModules`).
9. **Personal upstream flake inputs**: `gradle2nix` and `minecraftManifests` are pinned in `flake.lock` to `github:surfaceflinger/*` repositories.

## Where to Change X

| Task                                                                   | Start Here                                                                    |
| ---------------------------------------------------------------------- | ----------------------------------------------------------------------------- |
| Add or update a mod recipe                                             | `packages/mods/<mod>/default.nix` + `./scripts/lock-mod.py`                   |
| Add or update a resourcepack / datapack                                | `packages/{resourcepacks,datapacks}/<name>/default.nix`                       |
| Update Mojang version manifests or MC jars                             | `builders/mojang.nix` (`nix flake update minecraftManifests`)                 |
| Add a Loom / NeoForm / Ploceus offline cache entry                     | `builders/*/caches.nix` (+ `builders/{fabric,ornithe,ploceus}/versions.json`) |
| Change shared Gradle build hooks or offline flags                      | `builders/common.nix` and `builders/<loader>/build.nix`                       |
| Add a modpack module option                                            | `lib/modpack/module.nix` (and `USAGE.md`)                                     |
| Change config file format rendering or path validation                 | `lib/modpack/files.nix`                                                       |
| Change modpack manifest, license audit, or payload staging             | `lib/modpack/helpers/verify-modpack.py`                                       |
| Change Fabric/NeoForge dependency or mixin verification                | `lib/modpack/helpers/dependencies.py` + `packages/devel/check-mod-versions/`  |
| Change `.mrpack`, Prism `.zip`, or `.server` packaging                 | `lib/modpack/{mrpack,prism,server}.nix`                                       |
| Change server symlink upgrade behavior                                 | `lib/modpack/helpers/link-server.py`                                          |
| Add a reusable modpack feature mixin or pack                           | `modules/features/<name>.nix` or `packages/packs/<name>/default.nix`          |
| Change formatting or linting rules                                     | `flake.nix` (`treefmt` block)                                                 |
| Loader-specific build workarounds (Stonecutter, EMF, Fuzs, NFRT, etc.) | `docs/*.md`                                                                   |
