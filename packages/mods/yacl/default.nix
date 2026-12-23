{
  fetchFromGitHub,
  lib,
  replaceVars,
}:

{
  common = {
    license = lib.licenses.lgpl3Plus;
    purpose = [
      "client"
      "server"
    ];
  };

  versions."26.3" = {
    common = {
      version = "3.9.12+26.3";
      licenseFiles = [ "LICENSE" ];
      src = fetchFromGitHub {
        owner = "isXander";
        repo = "YetAnotherConfigLib";
        rev = "830a955d6e63368ed215a93e33a1c7cd97d05e4d"; # 3.9.12: main head
        hash = "sha256-AubWTC0Lttbyo/qQDZSszlS6fOs88KsNzFPg2fkg9tI=";
      };
    };

    loaders = lib.genAttrs [ "fabric" "neoforge" ] (loader: {
      gradleInstallFlags = [ ":26.3-${loader}:assemble" ];
      patches = [
        ./patches/common.patch
        (replaceVars ./patches/loader.patch { inherit loader; })
      ]
      ++ lib.optional (loader == "neoforge") ./patches/neoforge.patch;
      jarDir = "versions/26.3-${loader}/build/libs";
    });
  };
}
