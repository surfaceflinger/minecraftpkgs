{
  fetchFromGitHub,
  lib,
  callPackage,
  buildGradlePackage,
  gradleJdk21,
  gradleJdk25,
  gradle_9,
}:

let
  commonBuild =
    callPackage ../../../builders/neoforge/build.nix
      {
        inherit
          buildGradlePackage
          gradleJdk21
          gradleJdk25
          gradle_9
          ;
      }
      {
        pname = "mixintrace-reborn";
        version = "1.0";
        license = lib.licenses.mit;
        purpose = [
          "client"
          "server"
        ];
        src = fetchFromGitHub {
          owner = "IAFEnvoy";
          repo = "MixinTrace-Reborn";
          rev = "2d1af169d1d42a99a21add5e1e825d934579068b"; # 1.0: main head
          hash = "sha256-oRKob7vwh02vd9iYdsOpIhps+VCvIjVs3DXmFkw5ods=";
        };
        lockFile = ./locks/neoforge-26_3.lock;
        minecraftVersion = "26.3";
        gradleFlags = [ "--no-configuration-cache" ];
        gradleInstallFlags = [ ":26.1-unobfuscate:assemble" ];
        patches = [ ./patches/common.patch ];
        postInstall = ''
          mkdir -p $out/share/java
          find versions/26.1-unobfuscate/build/libs -maxdepth 1 -name '*-universal.jar' -exec cp {} $out/share/java/ \;
        '';
      };
in
{
  lockTarget = commonBuild;

  common = {
    license = lib.licenses.mit;
    purpose = [
      "client"
      "server"
    ];
  };

  versions."26.3" = {
    common.version = "1.0";

    loaders = {
      fabric.prebuilt = {
        src = "${commonBuild}/share/java/mixintrace-1.0-26.3-universal.jar";
        name = "mixintrace-1.0-26.3-universal.jar";
      };

      neoforge.prebuilt = {
        src = "${commonBuild}/share/java/mixintrace-1.0-26.3-universal.jar";
        name = "mixintrace-1.0-26.3-universal.jar";
      };
    };
  };
}
