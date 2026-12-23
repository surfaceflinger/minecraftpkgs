{ fetchFromGitHub, lib }:

{
  common = {
    license = lib.licenses.lgpl3Only;
    purpose = [
      "client"
      "server"
    ];
  };

  versions."26.3" = {
    common = {
      version = "1.1.6";
      licenseFiles = [ "LICENSE" ];
      src = fetchFromGitHub {
        owner = "TheBossMagnus";
        repo = "Config-Manager";
        rev = "1a83f95c83645d6f0e808e34de48e99b17bf4892"; # 1.1.6: untagged release commit
        hash = "sha256-xOimIHYGMLfGICSE65uslrGC/HYhaxPfMgfiEvrX9fw=";
      };
    };

    loaders = {
      fabric = {
        gradleInstallFlags = [ ":fabric:assemble" ];
        postPatch = ''
          sed -i "/include 'neoforge'/d; /include 'neoforge_coremod'/d" settings.gradle
        '';
        jarDir = "fabric/build/libs";
      };

      neoforge = {
        withLoomCache = true;
        gradleInstallFlags = [ ":neoforge_coremod:assemble" ];
        postPatch = ''
          sed -i "/include 'fabric'/d" settings.gradle
        '';
        jarDir = "neoforge_coremod/build/libs";
      };
    };
  };
}
