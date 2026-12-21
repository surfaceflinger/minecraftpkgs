{ fetchFromGitHub, lib }:

{
  common = {
    license = lib.licenses.lgpl3Only;
    purpose = [ "client" ];
    fabricApiVersion = "0.166.2+26.3";
  };

  versions."26.3" = {
    common = {
      version = "0.7.1+beta.1+26.3";
      src = fetchFromGitHub {
        owner = "coredex-source";
        repo = "AnimaticaRefabricated";
        rev = "35630d62638eb1b6639b4a3d2dd6ca990681c90d"; # 0.7.1+beta.1: main head
        hash = "sha256-nOoZY0k/yc4h7713WuKkUi/SOfZCgaxHu3xw+u0X75E=";
      };
      withStonecutter = true;
    };

    loaders = {
      fabric = {
        gradleInstallFlags = [ ":26.3-fabric:build" ];
        patches = [ ./patches/fabric.patch ];
        jarDir = "versions/26.3-fabric/build/libs";
      };

      neoforge = {
        gradleInstallFlags = [ ":26.3-neoforge:build" ];
        patches = [ ./patches/neoforge.patch ];
        jarDir = "versions/26.3-neoforge/build/libs";
      };
    };
  };
}
