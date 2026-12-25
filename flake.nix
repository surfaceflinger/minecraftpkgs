{
  description = "Nix-built Minecraft mods and modpacks";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable-small";
    flake-parts.url = "github:hercules-ci/flake-parts";
    treefmt-nix = {
      url = "github:numtide/treefmt-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    gradle2nix = {
      url = "github:surfaceflinger/gradle2nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    minecraftManifests = {
      url = "github:surfaceflinger/minecraft-manifests";
      flake = false;
    };
  };

  outputs =
    inputs@{ flake-parts, ... }:
    let
      inherit (inputs.nixpkgs) lib;
      packDirs = lib.filterAttrs (_: type: type == "directory") (builtins.readDir ./packages/packs);
      packModules = builtins.mapAttrs (name: _: ./packages/packs + "/${name}") packDirs;
    in
    flake-parts.lib.mkFlake { inherit inputs; } {
      imports = [ inputs.treefmt-nix.flakeModule ];
      systems = builtins.attrNames inputs.gradle2nix.builders;

      flake =
        let
          featureFiles = lib.filterAttrs (n: t: t == "regular" && lib.hasSuffix ".nix" n) (
            builtins.readDir ./modules/features
          );
          featureModules = lib.mapAttrs' (
            name: _: lib.nameValuePair (lib.removeSuffix ".nix" name) (./modules/features + "/${name}")
          ) featureFiles;
        in
        {
          modpackModules = featureModules // packModules;
          lib.mkModpack =
            {
              system,
              modules,
              specialArgs ? { },
            }:
            inputs.self.legacyPackages.${system}.mkModpack { inherit modules specialArgs; };
        };

      perSystem =
        { system, ... }:
        let
          pkgs = import inputs.nixpkgs { inherit system; };
          callDir =
            callPackage: dir:
            lib.concatMapAttrs (
              name: type:
              if type == "directory" then
                { ${name} = callPackage (dir + "/${name}") { }; }
              else if lib.hasSuffix ".nix" name then
                { ${lib.removeSuffix ".nix" name} = callPackage (dir + "/${name}") { }; }
              else
                { }
            ) (builtins.readDir dir);
          builderNames = builtins.attrNames (
            lib.filterAttrs (_: type: type == "directory") (builtins.readDir ./builders)
          );
          # 1. Shared build scope: builders, caches, devel helpers, and loaders.
          scope = lib.makeScope pkgs.newScope (
            self:
            let
              devel = callDir self.callPackage ./packages/devel;
              loaderPackages = callDir self.callPackage ./packages/loaders;
            in
            {
              inherit (inputs.gradle2nix.builders.${system}) buildGradlePackage;
              inherit (inputs) minecraftManifests;
              inherit devel loaderPackages;
              neoForgeLock = lib.importJSON ./packages/loaders/neoforge/gradle.lock;
              mojang = self.callPackage ./builders/mojang.nix { };
              mkNeoForgeServerRuntime = self.callPackage ./packages/loaders/neoforge/server-runtime.nix { };
              mkReproZip = import ./lib/mkReproZip.nix;
              caches = lib.genAttrs builderNames (
                name: self.callPackage (./builders + "/${name}/caches.nix") { }
              );
              builderHelpers = self.callPackage ./builders/common.nix { };
              fabricAndNeoForge = f: {
                fabric = f "fabric" "neoforge";
                neoforge = f "neoforge" "fabric";
              };
              loaders = lib.genAttrs builderNames (
                name: self.callPackage (./builders + "/${name}/build.nix") { }
              );
              prebuiltBuilder = self.callPackage ./builders/prebuilt.nix { };
            }
            // devel
          );
          # 2. Auto-discovered mod, resourcepack, and datapack matrices.
          develPackages = lib.filterAttrs (_: lib.isDerivation) scope.devel;
          inherit (scope) loaderPackages;
          inherit (inputs.self) modpackModules;
          inherit (inputs.gradle2nix.packages.${system}) gradle2nix;
          mods = scope.callPackage ./lib/mkMod.nix { inherit gradle2nix; } ./packages/mods;
          resourcepacks =
            scope.callPackage ./lib/mkPackAsset.nix { } "resourcepacks"
              ./packages/resourcepacks;
          datapacks = scope.callPackage ./lib/mkPackAsset.nix { } "datapacks" ./packages/datapacks;
          assetLegacyPackages = lib.foldl' lib.recursiveUpdate { } [
            mods.legacyPackages
            resourcepacks.legacyPackages
            datapacks.legacyPackages
          ];
          # 3. Modpack composition and flake exports.
          mkModpack = scope.callPackage ./lib/mkModpack.nix {
            inherit modpackModules;
            legacyPackages = assetLegacyPackages;
          };
          modpackConfigurations = builtins.mapAttrs (
            _: module: mkModpack { modules = [ module ]; }
          ) packModules;
          packPackages = lib.concatMapAttrs (name: pack: {
            "${name}-mrpack" = pack.mrpack;
            "${name}-zip" = pack.zip;
            "${name}-server" = pack.server;
          }) modpackConfigurations;
        in
        {
          treefmt = {
            projectRootFile = "flake.nix";
            settings.global.excludes = [
              "*.lock"
              "*.patch"
              "builders/ploceus/osl-versions/*.json"
            ];
            programs = {
              deadnix.enable = true;
              statix.enable = true;
              nixfmt = {
                enable = true;
                strict = true;
              };
              ruff-check = {
                enable = true;
                extendSelect = [
                  "I"
                  "UP"
                  "B"
                  "SIM"
                  "PLW"
                ];
                # Multi-line #!nix-shell shebangs trigger EXE005; non-CLI helpers/tests are not always +x.
                extendIgnore = [
                  "EXE001"
                  "EXE005"
                ];
              };
              ruff-format.enable = true;
              gofmt.enable = true;
              google-java-format = {
                enable = true;
                aospStyle = true;
              };
              taplo.enable = true;
              prettier = {
                enable = true;
                settings.proseWrap = "preserve";
              };
            };
            settings.formatter = {
              deadnix.priority = 1;
              statix.priority = 2;
              nixfmt.priority = 3;
              ruff-check = {
                priority = 1;
                # Ignore host ~/.config/ruff so local runs and nix flake check enforce identical rules.
                options = [ "--isolated" ];
              };
              ruff-format = {
                priority = 2;
                options = [ "--isolated" ];
              };
            };
          };

          checks =
            (import ./tests/modpack.nix {
              inherit
                pkgs
                mods
                mkModpack
                modpackModules
                ;
              inherit (scope) check-mod-versions;
            })
            // {
              pack-assets = scope.callPackage ./tests/pack-assets.nix { inherit datapacks resourcepacks; };
              prism = scope.callPackage ./tests/prism.nix { inherit mkModpack; };
            };

          packages = {
            inherit gradle2nix;
          }
          // develPackages
          // loaderPackages
          // mods.packages
          // resourcepacks.packages
          // datapacks.packages
          // packPackages;

          legacyPackages = assetLegacyPackages // {
            inherit mkModpack modpackConfigurations;
          };
        };
    };
}
