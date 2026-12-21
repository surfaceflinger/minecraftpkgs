{ fetchFromGitHub, lib }:

{
  common = {
    license = lib.licenses.lgpl3Only;
    purpose = [ "client" ];
  };

  versions."26.3" = {
    common = {
      version = "8.1.0";
      src = fetchFromGitHub {
        owner = "Rynnavinx";
        repo = "sodium-shadowy-path-blocks";
        tag = "8.1.0";
        hash = "sha256-8zzpWFAK4kiQrz2qrLAumL6dvKOL31BgZ4PEdZIr1Ws=";
      };
    };

    loaders = {
      fabric = {
        gradleInstallFlags = [ ":fabric:assemble" ];
        postPatch = ''
          sed -i "/^include('neoforge')$/d" settings.gradle
        '';
        jarDir = "fabric/build/libs";
      };

      neoforge = {
        withLoomCache = true;
        gradleInstallFlags = [ ":neoforge:assemble" ];
        postPatch = ''
          sed -i "/^include('fabric')$/d" settings.gradle
        '';
        jarDir = "neoforge/build/libs";
      };
    };
  };
}
