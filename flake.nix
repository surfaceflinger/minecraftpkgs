{
  description = "Nix-built Minecraft mods and modpacks";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable-small";
    flake-parts.url = "github:hercules-ci/flake-parts";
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
    flake-parts.lib.mkFlake { inherit inputs; } {
      systems = inputs.nixpkgs.lib.systems.flakeExposed;

      flake =
        let
          inherit (inputs.nixpkgs) lib;
          packDirs = lib.filterAttrs (_: type: type == "directory") (builtins.readDir ./packages/packs);
          featureFiles = lib.filterAttrs (n: t: t == "regular" && lib.hasSuffix ".nix" n) (
            builtins.readDir ./modules/features
          );
          packModules = builtins.mapAttrs (name: _: ./packages/packs + "/${name}") packDirs;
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
          inherit (pkgs) lib;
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
              mojang = self.callPackage ./builders/mojang.nix { };
              caches = lib.genAttrs builderNames (
                name: self.callPackage (./builders + "/${name}/caches.nix") { }
              );
              builderHelpers = self.callPackage ./builders/common.nix { };
              loaders = lib.genAttrs builderNames (
                name: self.callPackage (./builders + "/${name}/build.nix") { }
              );
              prebuiltBuilder = self.callPackage ./builders/prebuilt.nix { };
            }
            // devel
          );
          develPackages = lib.filterAttrs (_: lib.isDerivation) scope.devel;
          inherit (scope) loaderPackages;
          mods = scope.callPackage ./lib/mkMod.nix { } ./packages/mods;
          resourcepacks =
            scope.callPackage ./lib/mkPackAsset.nix { } "resourcepacks"
              ./packages/resourcepacks;
          datapacks = scope.callPackage ./lib/mkPackAsset.nix { } "datapacks" ./packages/datapacks;
          assetLegacyPackages = lib.foldl' lib.recursiveUpdate { } [
            mods.legacyPackages
            resourcepacks.legacyPackages
            datapacks.legacyPackages
          ];
          mkModpack = scope.callPackage ./lib/mkModpack.nix {
            inherit loaderPackages;
            legacyPackages = assetLegacyPackages;
          };
          packDirs = lib.filterAttrs (_: type: type == "directory") (builtins.readDir ./packages/packs);
          modpackConfigurations = builtins.mapAttrs (
            name: _: mkModpack { modules = [ (./packages/packs + "/${name}") ]; }
          ) packDirs;
          packPackages = lib.concatMapAttrs (name: pack: {
            "${name}-mrpack" = pack.mrpack;
            "${name}-zip" = pack.zip;
            "${name}-server" = pack.server;
          }) modpackConfigurations;
        in
        {
          packages = {
            inherit (inputs.gradle2nix.packages.${system}) gradle2nix;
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
