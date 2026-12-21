{ fetchFromGitHub, lib }:

{
  common = {
    license = lib.licenses.mpl20;
    purpose = [
      "client"
      "server"
    ];
    fabricApiVersion = "0.166.2+26.3";
  };

  versions."26.3" = {
    common = {
      version = "26.3.1";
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

    loaders = {
      fabric = {
        withNeoFormCache = true;
        gradleInstallFlags = [ ":Fabric:assemble" ];
        patches = [ ./patches/fabric.patch ];
        jarDir = "Fabric/build/libs";
      };

      neoforge = {
        gradleInstallFlags = [ ":NeoForge:assemble" ];
        # 26.3-v5 matches the 26.3.1 release; later catalogs moved past FML's SERVER enum.
        patches = [ ./patches/neoforge.patch ];
        jarDir = "NeoForge/build/libs";
      };
    };
  };
}
