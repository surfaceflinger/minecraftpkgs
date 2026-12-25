# Usage

## Building modpacks

Modpacks are exposed under `modpackConfigurations.<name>` with explicit `.mrpack`, `.zip`, and `.server` attributes, and as flat `<name>-mrpack`, `<name>-zip`, and `<name>-server` packages. Pick `.mrpack` or `.zip` for a client archive.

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
NIXPKGS_ALLOW_UNFREE=1 ./scripts/diff-pack.py .#functionally-optimized-mrpack .#nat-mrpack
```

Client packs use [Config Manager](https://modrinth.com/mod/configmanager) by default, placing managed configs (including `options.txt` and `servers.dat`) in `config/modpack_defaults/` so user edits survive updates. With `autoVersion = true`, `.mrpack` builds append an 8-character hash of the index, icon and overrides to `versionId`. This includes Minecraft and loader versions.

Each `.mrpack`, `.zip` and `.server` exposes a `.manifest` JSON file with versions, SHA-256 checksums and licenses for mods and pack assets. `files` records checksums of generated and supplied configuration files by installed path. Prism exports also include the `instance.cfg` checksum under `prism`. `diff-pack.py` compares both sections.

`free` is `false` if any item is unfree, `null` if licenses are missing and none are known to be unfree, and `true` otherwise. See `unfreeMods`, `unfreeAssets` and `unknownLicenses` for the affected entries.

Functionally Optimized and packs that inherit it enable **Mod Menu Helper** on 26.3. The helper declares resource format 104, newer than the game's 97.1. Its recipe explicitly allows that mismatch and adds the installed zip to `incompatibleResourcePacks` while selected. Remove it with `resourcepacks.mod-menu-helper = lib.mkForce null;`.

### Server runner

`server.run` uses the directory passed as its first argument (default `./server-data`). It links the pack's `mods/`, optional `datapacks/`, and server files into that directory. Set `JAVA_OPTS` for JVM flags and pass server arguments after the directory.

The runner records its links in `.minecraftpkgs-links.json`. On upgrade it refreshes or removes a link only if it still points to the recorded target. Local config files take precedence. On first use, move aside any existing `mods/` or `datapacks/` paths the pack supplies, including links from older runners without a record. Keep local changes and world data outside those directories. After an interrupted upgrade, correct any filesystem errors and rerun the same command with the record in place.

## Composing your own modpack

Modpacks use the NixOS module system (`lib.evalModules`), following the same split as `nixosModules` vs `nixosConfigurations`:

- `modpackModules.<name>` holds unevaluated module blueprints you import into `mkModpack` (both full packs like `functionally-optimized` and partial feature mixins like `delight` or `no-chat-reports`, which cannot build on their own).
- `modpackConfigurations.<name>` holds ready-to-build evaluated packs (`.mrpack`, `.zip`, `.server`) built from `packages/packs/*`.

Passing base packs into `mkModpack { modules = [ ... ]; }` is the standard way to compose your own pack:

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
                viaFabricPlus.forcedVersion = "1.8.x";
              }
            ];
          })
        ];
      };
    };
}
```

Inside a pack module, `mkModpack` supplies the same `modpackModules` collection during import resolution:

```nix
{ modpackModules, ... }: {
  imports = [ modpackModules.functionally-optimized modpackModules.max-graphics ];
}
```

You can also extend an already-evaluated pack with `.extendModules { modules = [ ... ]; }`, or drop `pack.server.symlinks` directly into a `nix-minecraft` server definition (`services.minecraft-servers.servers.<name>.symlinks = pack.server.symlinks;`).

### Modpack module options

- `name`, `pname`, `version`, `autoVersion`, `notes`, `icon`: pack metadata (`autoVersion` defaults to `true` for content-hashed `.mrpack` `versionId`s).
- `minecraftVersion`, `loader`, `loaderPackage`, `loaderVersion`: target environment. `.zip` and `.server` require a loader package with the requested version. The bundled Prism components support Fabric and NeoForge. NeoForge packages must expose a matching `minecraftVersion`. An `.mrpack` can use `loaderPackage = null` with an explicit `loaderVersion` for the launcher to fetch. Known NeoForge versions must match the target Minecraft version even when fetched externally.
- `mods`, `clientMods`, `serverMods`: attrsets of packages (identical derivations deduplicate across modules). Entries in `mods` are filtered automatically for client (`.mrpack` / `.zip`) and `.server` using each mod's `meta.purpose`. Set an entry to `lib.mkForce null` to drop it from a composed pack.
- `resourcepacks`, `extraResourcePacks`, `shaderpacks`, `activeShaderpack`, `datapacks`: pack assets (`resourcepacks` + `extraResourcePacks` auto-populate `options.txt`'s `resourcePacks` list; `activeShaderpack` defaults `config/iris.properties`'s `shaderPack`; `datapacks` are installed into both `.server/datapacks/` and client `datapacks/` with `global-datapacks` auto-injected so singleplayer worlds load them automatically).
- `datapackRequirements.<pack> = "<mod>"` or a list of mod names: include this datapack only on sides with all the named mods. Matcha compatibility packs inherit the base pack's requirements.
- `configManager.enable` / `configManager.package`: enabled by default on client; copies `managed = true` files into `config/modpack_defaults/`. `config/fabric_loader_dependencies.json` always goes directly into `config/` because the loader reads it before mods start.
- `globalDatapacks.enable` / `globalDatapacks.package`: injects `packages/devel/global-datapacks` when datapacks are present. A world-local pack takes priority over a global pack with the same filename. Set `mods.global-datapacks = null` to opt out on both sides or use `clientMods` or `serverMods` for one side. With the mod enabled, `server.smokeTest` checks the server's list of enabled datapacks after startup.
- `verify.enable` / `verify.ignoreMissing`: verification checks metadata, dependencies, mixin configurations, sides and release versions. Fabric uses the pinned loader's resolver, including dependency overrides. NeoForge uses Maven version ranges and JarJar selection, including installed optional dependencies. `ignoreMissing` exempts only absent required dependencies. The manifest always records licenses and rejects duplicate filenames and top-level IDs. With verification disabled, jars without recognized mod metadata are listed by filename.
- `prism`: optional `minMemory`, `maxMemory`, `jvmArgs`, `wrapperCommand`, `enableGamemode`, `useDiscreteGpu` written to `.zip`'s `instance.cfg`.
- `files.<relative-path>`: set `enable`, `side` (`"client"`, `"server"`, or `"both"`), `managed`, optional `mod`, and one of `settings` (auto-formatted as JSON, `fabric-deps` for `fabric_loader_dependencies.json`, TOML, Java `.properties`, or `options.txt` colon format; merges across modules), `text`, or `source`. When `mod` is set, the file is included only on sides where that package key is present after `meta.purpose`, `clientMods`, and `serverMods` are applied.
- `servers`: list of `{ name, ip, resourcePack ? "prompt", hidden ? false, icon ? null, viaFabricPlus.forcedVersion ? null }`, compiled into `servers.dat` with `mk-servers-dat`.

Use `mods`, `clientMods` or `serverMods` for jars and the corresponding asset options for `.zip` files. `mods/`, `datapacks/`, `resourcepacks/` and `shaderpacks/` are reserved. File destinations must be unique after applying Config Manager paths. A directory package can supply several zips in `share/minecraft/<kind>/`. The generated `options.txt` uses their installed filenames and defaults to the target client's data version. Existing player settings survive an upgrade; select any newly added or renamed packs in the resource pack screen.

Run the modpack regression tests with `NIXPKGS_ALLOW_UNFREE=1 nix flake check --impure`. The server boot tests are separate builds, as shown above.

## Adding or updating a mod

1. Create `packages/mods/<name>/default.nix` specifying `common.license`, `common.purpose`, and `versions."<mc>".loaders.<loader>` (or `versions."<mc>".shared` for universal builds).
2. Track the new file with git so the flake can see it:

   ```sh
   git add -N packages/mods/<name>/default.nix
   ```

3. Generate its Gradle lockfile:

   ```sh
   ./scripts/lock-mod.py <name> 26.3 fabric
   ```

   The script builds the package's `lockInfo` to prepare its source, patches and toolchains. It uses the recipe's Gradle version unless you pass `--gradle-wrapper <version>`. Either loader of a shared build updates the same lock. Independent builds keep separate locks. Only a successful run with a nonempty, valid artifact map replaces the destination.

   Avoid running two Loom lock runs for the same Minecraft version in parallel, as they share `~/.gradle/caches/fabric-loom/<ver>/`. Use `--clean-home` for a temporary Gradle home if already-cached artifacts are missing from a lock.

4. Build and verify offline:

   ```sh
   nix build .#<name>-fabric-26_3
   NIXPKGS_ALLOW_UNFREE=1 nix flake check --no-build --impure
   ```

To check packaged 26.3 mods and assets against Modrinth releases:

```sh
./scripts/check-updates.py 26.3
```

`UPDATE` and `AHEAD` compare the packaged version against the latest matching release. `DIFF` means the versions differ and the script cannot order them reliably. `UNAVAILABLE` means the project or matching release was not found.
