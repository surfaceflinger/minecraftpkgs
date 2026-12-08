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
- [x] Setup-hook snippet symlinking the cache into `GRADLE_USER_HOME` (check dir name ornithe-loom expects — likely same `fabric-loom`)
- [x] Pin `buildJdk` for the 1.8.9 era (Gradle 7.5 runs 8–18; game wants 8 — verify which actually survives Loom's decompile steps)
- [x] Sandboxed `nix build` of the example mod, then one real 1.8.9 mod

## CleanroomMC (1.12.2)

- [ ] Lock run vs `CleanroomModTemplate` (Gradle 9.8.1, JDK 17+/21) — stub `tokens.properties` with dummies first
- [ ] Normal build once, inspect caches — determine whether CleanroomGradle routes MC/MCP/SRG through Maven (lock covers it, nothing to do) or custom downloads (cache layer needed)
- [ ] If custom: `builders/cleanroom/caches.nix` + hook, same pattern as above
- [ ] Pin `buildJdk` (Gradle 9 needs 17+ to run; mod targets Java 8 bytecode — verify)
- [ ] Sandboxed `nix build` of the template, then one real 1.12.2 mod

## Shared (`minecraftpkgs`)

- [x] `lib/mkMod { pname, envs }` dispatching to `loaders/<loader>/build.nix`; flake merges per-mod maps into `packages`
- [x] One `gradle.lock` checked in per (mod × loader × mc), at `packages/mods/<mod>/locks/<env>.lock`
- [ ] Test matrix: 1.8.9 Ornithe × 1.12.2 Cleanroom × 26.3 Fabric, all three green before adding more mods

## Skipped NeoForge variants (26.3)

- `cloth-config` (`v26.3`): Architectury Loom (`dev.architectury.loom-no-remap:1.17-SNAPSHOT`) timed out resolving plugins from `maven.architectury.dev` and stalled 12m+ during NeoForge configuration under `--refresh-dependencies`.
- `scalablelux` (`port/neoforge/26.3.0`): uses `org.relativitymc.neo-loom` (`1.17.12`) with ephemeral PR artifact `26.2.0.200-pr-3403-port-26.3`, which failed after 3 download attempts.

## Loaders (plain versioned packages, no env matrix)

Loaders run across MC versions, so no matrix: `version + src + lock`.

- [x] `packages/loaders/fabric-loader/`
- [x] `packages/loaders/neoforge/` (universal jar only)
- [ ] `packages/loaders/quilt-loader/`
- [ ] Forge — prebuilt fat jar, plain `fetchurl`

### Launch closure (needed before Prism instance export)

An instance zip must be launchable offline, which needs more than the loader jar:

- [ ] Decide per loader: vendor the full runtime closure, or emit only the version
  (`mmc-pack.json` component) and let Prism download it. Vendoring is the only
  offline-reproducible option, and the user wants that.
- [ ] NeoForge: `universal.jar` + the `version.json` inside the installer
  (libraries, `mainClass`, JVM/game args) + FML/bootstraplauncher libraries.
  The installer is *not* wanted as a package; only its metadata matters.
- [ ] Fabric: `fabric-loader` jar + `fabric-loader.json` profile (libraries, mainClass).
- [ ] Per-version: MC client jar, asset index + assets objects, natives.
- [ ] Instance metadata: `mmc-pack.json` (component + version), `instance.cfg`,
  mods/config overrides.

## Resourcepacks / datapacks (MC-version table, no loader axis, no build)

Correction to the earlier "no matrix" call: packs do cut separate
releases per MC (pack_format / data-format bumps), so each gets a
version table — but keyed by MC version only, no loader, no lock, no
JDK, just fetch/unzip:

```nix
# packages/resourcepacks/faithful/default.nix
{ lib, ... }: lib.mkPackAsset {
  versions = { "26_3" = …src…; "26_1" = …src…; };
}
```

- [x] `lib/mkPackAsset { versions }` (fetch + unpack/zip only)
- [x] `packages/resourcepacks/matcha-flavoured/`, `packages/datapacks/matcha-flavoured/` (first packaged instances)
- [ ] `packages/resourcepacks/faithful/`, `packages/datapacks/terralith/` as first instances

## Packs (assemble, never build)

Long-term output: `.mrpack` / PrismLauncher instance zips.
`packages/packs/<pack>/default.nix` pins the env once; entries resolve
to that env's derivations. Jars go in `overrides/mods/` (we are the
source — no URLs/hash-chasing). Packs assemble only, and stay leaf
derivations (never dependencies of mods).
