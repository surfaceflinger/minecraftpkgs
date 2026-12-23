{ fetchFromGitHub, lib }:

let
  license = [
    lib.licenses.mpl20
    lib.licenses.lgpl21Only # Forge
    lib.licenses.unfree # assets
  ];
in
{
  common = {
    inherit license;
    purpose = [
      "client"
      "server"
    ];
  };

  versions."26.3" = {
    common = {
      version = "26.3.1";
      # Reproducibility: strip build timestamps written into MANIFEST.MF and jar entries.
      normalizeJars = true;
      src = fetchFromGitHub {
        owner = "Fuzss";
        repo = "forgeconfigapiport";
        tag = "v26.3.1-mc26.3.x";
        hash = "sha256-TYiegCSwj6ZVBh1lP+jLGIuyCUpC4gAc60JyP5COqDI=";
      };
      gradleFlags = [
        "-I"
        "toolchain.gradle"
      ];
    };

    loaders = lib.genAttrs [ "fabric" "neoforge" ] (
      loader:
      let
        platform = if loader == "fabric" then "Fabric" else "NeoForge";
      in
      {
        license = license ++ lib.optional (loader == "fabric") lib.licenses.lgpl3Only; # Night Config
        withNeoFormCache = true;
        gradleInstallFlags = [ ":${platform}:assemble" ];
        # 26.3-v5 matches the 26.3.1 release; later catalogs moved past FML's SERVER enum.
        patches = [
          ./patches/common.patch
          ./patches/${loader}.patch
        ];
        jarDir = "${platform}/build/libs";
      }
    );
  };
}
