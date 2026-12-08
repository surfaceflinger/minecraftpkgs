{
  callPackage,
  gradleJdk25,
}:

let
  # Keep in sync with the neoform-runtime entry in locks/neoforge-26_3.lock.
  version = "2.0.18";
  sourcesHash = "sha256-wWiwVAplClkBZ+KWshhFUiaGuwIy6OOSErm0r1QR/mU=";
in
{
  "net.neoforged:neoform-runtime:${version}"."neoform-runtime-${version}-all.jar" =
    src:
    callPackage ./nfrt-offline.nix { jdk = gradleJdk25; } {
      inherit src sourcesHash version;
      launcherManifest = callPackage ../../../builders/neoforge/caches.nix {
        minecraftVersion = "26.3";
      };
    };
}
