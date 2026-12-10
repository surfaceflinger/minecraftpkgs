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

      perSystem =
        { system, ... }:
        let
          pkgs = import inputs.nixpkgs { inherit system; };
          builders = inputs.gradle2nix.builders.${system};
          scope = pkgs.lib.makeScope pkgs.newScope (self: {
            inherit (builders) buildGradlePackage;
            inherit (inputs) minecraftManifests;
            mojang = self.callPackage ./builders/mojang.nix { };
            gradle_7 = self.callPackage ./packages/devel/gradle_7 { };
            gradle_9_4 = self.callPackage ./packages/devel/gradle_9_4 { };
            gradle_9_7 = self.callPackage ./packages/devel/gradle_9_7 { };
            gradleJdk21 = self.callPackage ./packages/devel/gradle-jdk {
              jdk = pkgs.jdk21;
              javaVersion = "21";
            };
            gradleJdk25 = self.callPackage ./packages/devel/gradle-jdk {
              jdk = pkgs.jdk25;
              javaVersion = "25";
            };
          });
          loaders = pkgs.lib.genAttrs [ "fabric" "neoforge" "ornithe" "ploceus" ] (
            name: scope.callPackage (./builders + "/${name}/build.nix") { }
          );
          mods = scope.callPackage ./lib/mkMod.nix {
            inherit loaders;
            prebuiltBuilder = scope.callPackage ./builders/prebuilt.nix { };
          } ./packages/mods;
          resourcepacks =
            scope.callPackage ./lib/mkPackAsset.nix { } "resourcepacks"
              ./packages/resourcepacks;
          datapacks = scope.callPackage ./lib/mkPackAsset.nix { } "datapacks" ./packages/datapacks;
        in
        {
          packages = {
            inherit (inputs.gradle2nix.packages.${system}) gradle2nix;
            inherit (scope) gradle_7;
            neoforge = scope.callPackage ./packages/loaders/neoforge {
              neoformArtifacts = scope.callPackage ./builders/neoforge/caches.nix { };
            };
            fabric-loader = scope.callPackage ./packages/loaders/fabric-loader {
              loomCache = scope.callPackage ./builders/fabric/caches.nix { } { minecraftVersion = "1.20.2"; };
            };
          }
          // mods.packages
          // resourcepacks.packages
          // datapacks.packages;

          legacyPackages = pkgs.lib.foldl' pkgs.lib.recursiveUpdate { } [
            mods.legacyPackages
            resourcepacks.legacyPackages
            datapacks.legacyPackages
          ];
        };
    };
}
