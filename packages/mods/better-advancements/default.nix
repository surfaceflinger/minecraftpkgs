{
  fetchFromGitHub,
  gradle_9_7,
  lib,
}:

{
  common = {
    license = {
      fullName = "Don't Be a Jerk";
      shortName = "Dont-Be-a-Jerk";
      url = "https://github.com/way2muchnoise/BetterAdvancements/blob/master/LICENSE.md";
      free = false;
    };
    purpose = [ "client" ];
  };

  versions."26.3" = {
    common = {
      version = "0.6.0.81";
      licenseFiles = [ "LICENSE.md" ];
      src = fetchFromGitHub {
        owner = "way2muchnoise";
        repo = "BetterAdvancements";
        rev = "aeb99d07e624336c62559a0555b45d1d64d41d2c"; # 0.6.0.81: master head
        hash = "sha256-MbkyV6Z2NqyXGLdoZsem+zgGY3fEcgljax2ouR5xAkc=";
      };
      gradle = gradle_9_7;
      withLoomCache = true;
    };

    loaders = lib.genAttrs [ "fabric" "neoforge" ] (
      loader:
      let
        platform = if loader == "fabric" then "Fabric" else "NeoForge";
      in
      {
        gradleInstallFlags = [ ":${platform}:shadowJar" ];
        patches = [
          ./patches/common.patch
          ./patches/${loader}.patch
        ];
        postInstall = ''
          mkdir -p $out/share/java
          cp output/BetterAdvancements-${platform}-*.jar "$out/share/java/"
        '';
      }
    );
  };
}
