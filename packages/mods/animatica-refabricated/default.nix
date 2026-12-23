{ fetchFromGitHub, lib }:

{
  common = {
    license = lib.licenses.lgpl3Only;
    purpose = [ "client" ];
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

    loaders = lib.genAttrs [ "fabric" "neoforge" ] (loader: {
      gradleInstallFlags = [ ":26.3-${loader}:build" ];
      patches = [
        ./patches/common.patch
        ./patches/${loader}.patch
      ];
      jarDir = "versions/26.3-${loader}/build/libs";
    });
  };
}
