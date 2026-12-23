{
  fetchFromGitHub,
  gradle_9_7,
  lib,
}:

{
  common = {
    license = lib.licenses.mpl20;
    purpose = [ "client" ];
  };

  versions."26.3" = {
    common = {
      version = "1.15.2";
      src = fetchFromGitHub {
        owner = "Qendolin";
        repo = "better-clouds";
        tag = "v1.15.2";
        hash = "sha256-ZY7LYjgpWHDL659GoNb4Xm1cQyDcmiqK6sDgiDtbCB4=";
      };
      gradle = gradle_9_7;
      withLoomCache = true;
      withNeoFormCache = true;
      postPatch = ''
        sed -i 's/^deps\.fabric_api=.*/deps.fabric_api=0.166.2+26.3/' gradle.properties
      '';
    };

    loaders = lib.genAttrs [ "fabric" "neoforge" ] (loader: {
      gradleInstallFlags = [ ":${loader}:build" ];
      patches = lib.optional (loader == "neoforge") ./patches/neoforge.patch;
      jarDir = "${loader}/build/libs";
    });
  };
}
