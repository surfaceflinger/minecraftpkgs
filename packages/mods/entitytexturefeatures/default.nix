{
  caches,
  fetchFromGitHub,
  gradle_9_4,
  lib,
  replaceVars,
}:

let
  chain = map (minecraftVersion: caches.fabric { inherit minecraftVersion; }) [
    "26.3"
    "1.21.9"
    "1.21.11"
    "26.1"
    "26.2"
  ];
in
{
  common = {
    license = lib.licenses.lgpl3Only;
    purpose = [ "client" ];
  };

  versions."26.3" = {
    common = {
      version = "7.2.11";
      licenseFiles = [ "LICENSE" ];
      src = fetchFromGitHub {
        owner = "Traben-0";
        repo = "Entity_Texture_Features";
        tag = "v7.2.11";
        hash = "sha256-Sz5ToVUc8ytaqAT/OFcRCet6zAu3K2bZfB3bTp/Xpkk=";
      };
      gradle = gradle_9_4;
      withLoomCache = false;
      enableParallelInstalling = false;
      gradleFlags = [ "--no-configuration-cache" ];
      postConfigureExtra = ''
        loom="$GRADLE_USER_HOME/caches/essential-loom"
        mkdir -p "$loom"
        for cache in ${lib.concatStringsSep " " chain}; do
          cp -rL "$cache"/. "$loom/"
          # Each version supplies the same read-only launcher manifests.
          chmod -R u+w "$loom"
        done
        for v in 1.21.9 1.21.11; do
          install -Dm644 -t "$loom/$v/layered/working_dir/layered_hash_40545/mojang" "$loom/$v/"{client,server}.txt
        done
      '';
    };

    loaders = lib.genAttrs [ "fabric" "neoforge" ] (loader: {
      gradleInstallFlags = [ ":26.3-${loader}:build" ];
      patches = [
        ./patches/common.patch
        (replaceVars ./patches/loader.patch { neoforge = lib.boolToString (loader == "neoforge"); })
      ]
      ++ lib.optional (loader == "fabric") ./patches/fabric.patch;
      jarDir = "versions/26.3-${loader}/build/libs";
    });
  };
}
