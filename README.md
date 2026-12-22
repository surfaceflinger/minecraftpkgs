# minecraftpkgs

Nix-built Minecraft mods, loaders, resourcepacks, datapacks, and composable modpacks. Mods are built from source offline using our `gradle2nix` fork rather than fetching prebuilt jars whenever source is available.

## Building packages

Individual mods are exposed both as flat flake packages (`<mod>-<loader>-<mc_slug>`) and in a nested `<mc>.<loader>.<mod>` tree under `legacyPackages`:

```sh
# Flat package name
nix build .#lithium-fabric-26_3

# Nested access (version -> loader -> mod)
nix build .#'"26.3".fabric.lithium'
nix build .#'"26.3".neoforge.lithium'

# Loaders, resourcepacks, datapacks
nix build .#fabric-loader
nix build .#neoforge
nix build .#sodium-translations-resourcepack-26_3
nix build .#continents-datapack-26_3
```

Some packages carry unfree upstream licenses (for example Sodium's PolyForm Shield or All Rights Reserved mods and packs). Allow unfree packages when building them:

```sh
NIXPKGS_ALLOW_UNFREE=1 nix build --impure .#'"26.3".fabric.sodium'
```

## Building modpacks

Modpacks are exposed under `modpackConfigurations.<name>` with explicit `.mrpack`, `.zip`, and `.server` attributes, and as flat `<name>-mrpack`, `<name>-zip`, and `<name>-server` packages. `nix build .#modpackConfigurations.<name>` itself does not build a client archive—you must pick `.mrpack` or `.zip`. Included packs: `functionally-optimized`, `nat`, `matcha`, `matcha-delightful`, and `matcha-delightful-optimized`.

```sh
# Client .mrpack (downloads the loader outside Nix; prints a warning on evaluation)
NIXPKGS_ALLOW_UNFREE=1 nix build --impure .#modpackConfigurations.functionally-optimized.mrpack

# Client MultiMC/Prism .zip (bundles our own source-built fabric-loader / neoforge jars)
NIXPKGS_ALLOW_UNFREE=1 nix build --impure .#functionally-optimized-zip

# Server directory (mods/, config/, datapacks/, loader/)
NIXPKGS_ALLOW_UNFREE=1 nix build --impure .#functionally-optimized-server

# Server .zip archive, runnable launcher, and offline sandboxed boot smoke test (Fabric and NeoForge)
NIXPKGS_ALLOW_UNFREE=1 nix build --impure .#modpackConfigurations.matcha-delightful-optimized.server.zip
NIXPKGS_ALLOW_UNFREE=1 nix run --impure .#modpackConfigurations.matcha-delightful-optimized.server.run -- ./my-server
NIXPKGS_ALLOW_UNFREE=1 nix build --impure .#modpackConfigurations.matcha-delightful-optimized.server.smokeTest

# Diff two packs (including license audit)
NIXPKGS_ALLOW_UNFREE=1 ./scripts/diff-pack.sh .#functionally-optimized-mrpack .#nat-mrpack
```

Client packs use [Config Manager](https://modrinth.com/mod/configmanager) by default, placing managed configs (including `options.txt` and `servers.dat`) in `config/modpack_defaults/` so user edits survive updates. Every pack build automatically verifies mod dependencies, version ranges, conflicts, and client/server side compatibility (`lib/verify-modpack.py`) and emits a `passthru.manifest` JSON file. `.mrpack` builds append an 8-character content hash to `versionId` (`autoVersion = true`) so Prism Launcher detects updates automatically.

## Composing your own modpack

Modpacks use the NixOS module system (`lib.evalModules`), following the `modpackModules` / `modpackConfigurations` convention. `modpackModules` exposes both full packs (`functionally-optimized`, `nat`, `matcha`, `matcha-delightful`, `matcha-delightful-optimized`) and reusable feature mixins (`matcha-flavoured`, `delight`, `visuals`, `no-chat-reports`, `max-graphics`):

```nix
{
  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable-small";
    minecraftpkgs.url = "github:surfaceflinger/minecraftpkgs";
  };

  outputs = { minecraftpkgs, ... }:
    let
      system = "x86_64-linux";
    in
    {
      modpackConfigurations.my-smp = minecraftpkgs.lib.mkModpack {
        inherit system;
        modules = [
          minecraftpkgs.modpackModules.functionally-optimized
          minecraftpkgs.modpackModules.delight
          minecraftpkgs.modpackModules.no-chat-reports
          ({ mods, lib, ... }: {
            name = "My SMP";
            version = "1.0.0";

            mods = {
              inherit (mods) krypton;
              # Remove a mod inherited from the base pack (drops its FO config too)
              crash-assistant = lib.mkForce null;
            };

            # Structured configs merge recursively across modules
            files = {
              "config/iris.properties".settings.enableShaders = lib.mkForce true;
              "options.txt".settings.renderDistance = lib.mkForce 12;
              "config/fastquit.toml".enable = false;
            };

            # Declarative client server list (generated as servers.dat NBT)
            servers = [
              {
                name = "My Server";
                ip = "smp.example.org";
                resourcePack = "enabled";
                viaFabricPlus.forcedVersion = "26.3";
              }
            ];
          })
        ];
      };
    };
}
```

You can also extend an already-evaluated pack with `.extendModules { modules = [ ... ]; }`, or drop `pack.server.symlinks` directly into a `nix-minecraft` server definition (`services.minecraft-servers.servers.<name>.symlinks = pack.server.symlinks;`).

### Modpack module options

- `name`, `pname`, `version`, `autoVersion`, `notes`, `icon`: pack metadata (`autoVersion` defaults to `true` for content-hashed `.mrpack` `versionId`s).
- `minecraftVersion`, `loader`, `loaderPackage`, `loaderVersion`: target environment (`loaderPackage` and `loaderVersion` default to our `fabric-loader` / `neoforge` packages).
- `mods`, `clientMods`, `serverMods`: attrsets of packages (identical derivations deduplicate across modules). Entries in `mods` are filtered automatically for client (`.mrpack` / `.zip`) and `.server` using each mod's `meta.purpose`. Set an entry to `lib.mkForce null` to drop it from a composed pack.
- `resourcepacks`, `extraResourcePacks`, `shaderpacks`, `activeShaderpack`, `datapacks`: pack assets (`resourcepacks` + `extraResourcePacks` auto-populate `options.txt`'s `resourcePacks` list; `activeShaderpack` defaults `config/iris.properties`'s `shaderPack`; `datapacks` are installed into both `.server/datapacks/` and client `datapacks/` with `global-datapacks` auto-injected so singleplayer worlds load them automatically).
- `configManager.enable` / `configManager.package`: enabled by default on client; copies `managed = true` files into `config/modpack_defaults/`.
- `globalDatapacks.enable` / `globalDatapacks.package`: enabled by default when `datapacks` is non-empty; injects our minimal MIT-licensed `packages/devel/global-datapacks` mod.
- `verify.enable` / `verify.ignoreMissing`: enabled by default; checks mod dependencies, SemVer/Maven ranges, conflicts, side restrictions, and clean release versions at build time and emits `passthru.manifest` (with per-mod `license` and `free` flags).
- `prism`: optional `minMemory`, `maxMemory`, `jvmArgs`, `wrapperCommand`, `enableGamemode`, `useDiscreteGpu` written to `.zip`'s `instance.cfg`.
- `files.<relative-path>`: set `enable`, `side` (`"client"`, `"server"`, or `"both"`), `managed`, optional `mod` (skips the file when `mods.<mod>` is `null`), and one of `settings` (auto-formatted as JSON, `fabric-deps` for `fabric_loader_dependencies.json`, TOML, Java `.properties`, or `options.txt` colon format; merges across modules), `text`, or `source`.
- `servers`: list of `{ name, ip, resourcePack ? "prompt", hidden ? false, icon ? null, viaFabricPlus.forcedVersion ? null }`, compiled into `servers.dat` with `mk-servers-dat`.

## Adding or updating a mod

1. Create `packages/mods/<name>/default.nix` specifying `common.license`, `common.purpose`, and `versions."<mc>".loaders.<loader>` (or `versions."<mc>".shared` for universal builds).
2. Track the new file with git so the flake can see it:

   ```sh
   git add -N packages/mods/<name>/default.nix
   ```

3. Generate its Gradle lockfile:

   ```sh
   ./scripts/lock-mod.sh <name> 26.3 fabric
   ```

   Avoid running two Loom lock runs for the same Minecraft version in parallel, as they share `~/.gradle/caches/fabric-loom/<ver>/`.

4. Build and verify offline:

   ```sh
   nix build .#<name>-fabric-26_3
   NIXPKGS_ALLOW_UNFREE=1 nix flake check --no-build --impure
   ```

To check packaged 26.3 mods and assets against Modrinth releases:

```sh
./scripts/check-updates.sh 26.3
```

## Layout

```text
flake.nix                    # flake wiring and auto-discovery
builders/                    # offline loader builders and Mojang/Loom/NFRT caches
lib/                         # mkMod, mkPackAsset, mkModpack, verify-modpack.py
modules/features/            # reusable modpack feature mixins (matcha-flavoured, delight, visuals, ...)
packages/
  devel/                     # pinned Gradles, gradle-jdk wrappers, mk-servers-dat
  loaders/                   # fabric-loader, neoforge
  mods/                      # mod specs, patches, and gradle.lock files
  resourcepacks/             # resourcepack specs
  datapacks/                 # datapack specs
  packs/                     # full composable modpacks (functionally-optimized, nat, matcha*)
scripts/                     # lock-mod.sh, check-updates.sh, diff-pack.sh, modrinth-utils.sh
docs/                        # loader/build notes and packaging checklists
```
