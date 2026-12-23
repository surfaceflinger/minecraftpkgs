{ fetchFromGitHub, lib }:

{
  common = {
    license = lib.licenses.mit;
    purpose = [
      "client"
      "server"
    ];
  };

  versions."26.3" = {
    common = {
      version = "1.0";
      licenseFiles = [ "LICENSE" ];
      src = fetchFromGitHub {
        owner = "IAFEnvoy";
        repo = "MixinTrace-Reborn";
        rev = "2d1af169d1d42a99a21add5e1e825d934579068b"; # 1.0: main head
        hash = "sha256-oRKob7vwh02vd9iYdsOpIhps+VCvIjVs3DXmFkw5ods=";
      };
    };

    shared = {
      loader = "neoforge";
      jar = "mixintrace-1.0-26.3-universal.jar";
      gradleFlags = [ "--no-configuration-cache" ];
      gradleInstallFlags = [ ":26.1-unobfuscate:assemble" ];
      patches = [ ./patches/common.patch ];
      postInstall = ''
        mkdir -p $out/share/java
        cp versions/26.1-unobfuscate/build/libs/*-universal.jar "$out/share/java/"
      '';
    };

    loaders = {
      fabric = { };
      neoforge = { };
    };
  };
}
