# minecraftpkgs

Nix-built Minecraft mods, loaders, resourcepacks, datapacks, and composable modpacks. Mods are built from source offline using our [`gradle2nix`](https://github.com/surfaceflinger/gradle2nix) fork rather than fetching prebuilt jars whenever source is available.

- [USAGE.md](USAGE.md) for modpack composition, module options, server runners, and adding/updating mods
- [ARCHITECTURE.md](ARCHITECTURE.md) for module boundaries, data flows, invariants, and where to change things
- [CONTRIBUTING.md](CONTRIBUTING.md) for formatting, testing, and contributor workflow
- [CREDITS.md](CREDITS.md) for prior art and upstream tools

## Quick start

Requires Nix with flakes enabled (`experimental-features = nix-command flakes`).

```sh
# Mods (flat or nested <mc>.<loader>.<mod>)
nix build .#lithium-fabric-26_3
nix build .#'"26.3".fabric.lithium'
nix build .#'"26.3".neoforge.lithium'

# Loaders, resourcepacks, datapacks
nix build .#fabric-loader
nix build .#neoforge
nix build .#sodium-translations-resourcepack-26_3
NIXPKGS_ALLOW_UNFREE=1 nix build --impure .#continents-datapack-26_3

# Modpacks (.mrpack, Prism .zip, .server)
NIXPKGS_ALLOW_UNFREE=1 nix build --impure .#functionally-optimized-zip
NIXPKGS_ALLOW_UNFREE=1 nix build --impure .#functionally-optimized-server
NIXPKGS_ALLOW_UNFREE=1 nix run --impure .#modpackConfigurations.matcha-delightful-optimized.server.run -- ./my-server

# Format and run all checks (formatting, modpack/verifier tests, pack assets, Prism)
nix fmt
NIXPKGS_ALLOW_UNFREE=1 nix flake check --impure
```

Some packaged mods and assets carry unfree upstream licenses (for example Sodium's PolyForm Shield or All Rights Reserved mods and packs). Pass `NIXPKGS_ALLOW_UNFREE=1` with `--impure` (or allow them in your nixpkgs config) when building them.

Included modpacks: `functionally-optimized`, `nat`, `matcha`, `matcha-delightful`, and `matcha-delightful-optimized`.

## Layout

```text
flake.nix                    # flake wiring, auto-discovery, and treefmt-nix
builders/                    # offline loader builders and Mojang/Loom/NFRT caches
lib/                         # Nix package builders (mkMod, mkPackAsset, mkModpack, mkReproZip) + lib/helpers/
lib/modpack/                 # Nix modpack assembly (options, files, assets, mrpack, Prism, server) + lib/modpack/helpers/
tests/                       # flake checks and Python verification suites
modules/features/            # reusable modpack feature mixins (matcha-flavoured, delight, visuals, ...)
packages/
  devel/                     # Gradle, JDK wrappers, loader verification tools, mk-servers-dat
  loaders/                   # fabric-loader, neoforge
  mods/                      # mod specs, patches, and gradle.lock files
  resourcepacks/             # resourcepack specs
  datapacks/                 # datapack specs
  packs/                     # full composable modpacks (functionally-optimized, nat, matcha*)
scripts/                     # lock-mod.py, check-updates.py, diff-pack.py, modrinth-utils.py
docs/                        # loader/build notes and packaging checklists
```

## License

The Nix expressions, tooling, and scripts in this repository are licensed under the [MIT License](LICENSE). Packaged upstream mods, loaders, resourcepacks, and datapacks remain under their own upstream licenses, declared in each recipe's `meta.license` and recorded in built modpack manifests.
