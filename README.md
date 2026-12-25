# minecraftpkgs

Nix-built Minecraft mods, loaders, resourcepacks, datapacks, and composable modpacks. Mods are built from source offline using our [`gradle2nix`](https://github.com/surfaceflinger/gradle2nix) fork rather than fetching prebuilt jars whenever source is available.

- [docs/USAGE.md](docs/USAGE.md) for modpack composition, module options, server runners, and adding/updating mods
- [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) for module boundaries, data flows, invariants, and where to change things
- [CONTRIBUTING.md](CONTRIBUTING.md) for formatting, testing, and contributor workflow
- [docs/CREDITS.md](docs/CREDITS.md) for prior art and upstream tools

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

### Customizing a modpack in your own flake

Extend a built-in pack module (like `functionally-optimized`) with extra mods or config overrides:

```nix
{
  inputs.minecraftpkgs.url = "github:surfaceflinger/minecraftpkgs";

  outputs =
    { minecraftpkgs, ... }:
    let
      system = "x86_64-linux";
      pack = minecraftpkgs.lib.mkModpack {
        inherit system;
        modules = [
          minecraftpkgs.modpackModules.functionally-optimized
          (
            { mods, ... }:
            {
              name = "My Pack";
              mods = {
                inherit (mods) viafabricplus;
              };
            }
          )
        ];
      };
    in
    {
      packages.${system} = {
        default = pack.zip;
        server = pack.server;
      };
    };
}
```

Then build the Prism client `.zip` with `NIXPKGS_ALLOW_UNFREE=1 nix build --impure` (or `.#server` for the dedicated server).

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
docs/                        # USAGE.md, ARCHITECTURE.md, CREDITS.md, DEBT.md + docs/devel/ build notes
```
