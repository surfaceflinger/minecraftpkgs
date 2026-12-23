# Debt / future work: old-MC mod environments

Targets: OrnitheMC 1.8.9, CleanroomMC 1.12.2, current Fabric (26.3).
Focus now is Fabric 26.3; the two older environments are queued below.

Proven so far: our `gradle2nix` fork locks Gradle 7.5 through 9.x
(8.14.7 to build the tool; 9.8.2 + Loom 1.19.4 lock verified green).
No `plugin/gradle90` shim needed. Versioned plugin names (`gradle81`, …)
are minimum-version floors, not ceilings — do not rename.

## OrnitheMC (1.8.9)

- [x] Lock run: our `gradle2nix` vs `ornithe-example-mod` (Gradle 7.5.1, JDK 8–18) — expect green, confirm
- [x] Normal (non-nix) build once, inspect `~/.gradle/caches` — list everything ornithe-loom fetches outside Maven (MC jars, intermediary/feather mappings, manifest)
- [x] Vendor `builders/ornithe/caches.nix` mirroring `fabric2nix`'s `build-loom-caches.nix`, fed by explicit `minecraftVersion` (no Kotlin fork)
- [x] Copy the writable cache to `$GRADLE_USER_HOME/caches/ornithe-loom`.
- [x] Pin `buildJdk` for the 1.8.9 era (Gradle 7.5 runs 8–18; game wants 8 — verify which actually survives Loom's decompile steps)
- [x] Sandboxed `nix build` of the example mod, then one real 1.8.9 mod

## CleanroomMC (1.12.2)

- [ ] Lock run vs `CleanroomModTemplate` (Gradle 9.8.1, JDK 17+/21) — stub `tokens.properties` with dummies first
- [ ] Normal build once, inspect caches — determine whether CleanroomGradle routes MC/MCP/SRG through Maven (lock covers it, nothing to do) or custom downloads (cache layer needed)
- [ ] If custom: `builders/cleanroom/caches.nix` + hook, same pattern as above
- [ ] Pin `buildJdk` (Gradle 9 needs 17+ to run; mod targets Java 8 bytecode — verify)
- [ ] Sandboxed `nix build` of the template, then one real 1.12.2 mod

## Shared (`minecraftpkgs`)

- [x] `lib/mkMod.nix` dispatches to `builders/<loader>/build.nix`; the flake merges per-mod maps into `packages`.
- [x] One lock per build at `packages/mods/<mod>/locks/<loader>-<mc_slug>.lock`. Shared builds use `shared.loader`.
- [ ] Test matrix: 1.8.9 Ornithe × 1.12.2 Cleanroom × 26.3 Fabric, all three green before adding more mods

## Loaders (plain versioned packages, no env matrix)

Loaders run across MC versions, so no matrix: `version + src + lock`.

- [x] `packages/loaders/fabric-loader/`
- [x] `packages/loaders/neoforge/` (universal + installer jars)
- [ ] `packages/loaders/quilt-loader/`
- [ ] Forge — prebuilt fat jar, plain `fetchurl`

### Prism instance export and offline launch

- [x] Bundle the source-built Fabric Loader jar and generate the component from `fabric-installer.json`.
- [x] Bundle the NeoForge universal and installer jars and generate the component from `version.json` and `install_profile.json`.
- [x] Export `mmc-pack.json`, `instance.cfg`, mods and configuration in `.zip`.
- [x] Run Fabric and NeoForge dedicated servers offline, including the installer-selected NeoForge processor and libraries from the Gradle cache.
- [ ] Bundle the remaining client libraries, Minecraft client jar, asset index, asset objects and natives for offline first launch.
- [ ] Verify first launch in Prism with an empty cache and no network.

## Resourcepacks / datapacks

Pack releases follow Minecraft's resource and data formats. Recipes are
keyed by Minecraft version only:

```nix
{ lib, ... }: {
  common.license = lib.licenses.mit;
  versions."26.3" = { version = "1"; src = ./pack; };
}
```

- [x] `lib/mkPackAsset.nix` checks `pack.mcmeta` against the target client and creates a reproducible zip.
- [x] `packages/resourcepacks/matcha-flavoured/`, `packages/datapacks/matcha-flavoured/` (first packaged instances)
- [ ] `packages/resourcepacks/faithful/`, `packages/datapacks/terralith/` as first instances

## Packs (assemble, never build)

`packages/packs/<pack>/default.nix` selects the environment for `.mrpack`,
Prism `.zip`, and `.server` outputs. Jars go in `overrides/mods/` for
Modrinth and `minecraft/mods/` for Prism. Packs remain leaf derivations.
