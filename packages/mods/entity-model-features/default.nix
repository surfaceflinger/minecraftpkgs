{
  builderHelpers,
  fetchFromGitHub,
  gradle_9_4,
  lib,
}:

{
  common = {
    license = lib.licenses.lgpl3Only;
    purpose = [ "client" ];
  };

  versions."26.3" = {
    common = {
      version = "3.3.17";
      src = fetchFromGitHub {
        owner = "Traben-0";
        repo = "Entity_Model_Features";
        tag = "v3.3.17";
        hash = "sha256-t2f03GYzYSHlaAxus0YTbvs5GXYrJuwWKRC27iJjVtw=";
      };
      gradle = gradle_9_4;
      gradleFlags = [ "--no-configuration-cache" ];
      postConfigureExtra = builderHelpers.mkEssentialLoomCache {
        versions = [
          "26.3"
          "1.21.9"
          "1.21.11"
          "26.1"
          "26.2"
        ];
        mappedVersions = [
          "1.21.9:40545"
          "1.21.11:40545"
        ];
      };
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
