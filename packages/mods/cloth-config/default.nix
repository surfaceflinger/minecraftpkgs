{
  builderHelpers,
  fetchFromGitHub,
  lib,
}:

{
  common = {
    license = lib.licenses.lgpl3Only;
    purpose = [
      "client"
      "server"
    ];
  };

  versions."26.3" = {
    common = rec {
      version = "26.3.172";
      src = fetchFromGitHub {
        owner = "shedaniel";
        repo = "ClothConfig";
        rev = "bbefbaa842e24272777c798158084585f58ec857"; # 26.3.172: v26.3 head
        hash = "sha256-GGXS+p68FRPpaLsrnDBsFkEIoX39A1rjsYlIyAZpoHQ=";
      };
      # Reproducibility: pin Architectury's generated project ID from src.rev.
      postConfigureExtra = builderHelpers.seedArchitecturyProject src.rev;
      withLoomCache = true;
    };

    loaders = lib.genAttrs [ "fabric" "neoforge" ] (loader: {
      gradleInstallFlags = [ ":${loader}:assemble" ];
      patches = [
        ./patches/common.patch
        ./patches/${loader}.patch
      ];
      jarDir = "${loader}/build/libs";
    });
  };
}
