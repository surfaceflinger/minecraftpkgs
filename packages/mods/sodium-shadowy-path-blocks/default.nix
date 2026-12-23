{
  fabricAndNeoForge,
  fetchFromGitHub,
  lib,
}:

{
  common = {
    license = lib.licenses.lgpl3Only;
    purpose = [ "client" ];
  };

  versions."26.3" = {
    common = {
      version = "8.1.0";
      licenseFiles = [ "LICENSE.txt" ];
      src = fetchFromGitHub {
        owner = "Rynnavinx";
        repo = "sodium-shadowy-path-blocks";
        tag = "8.1.0";
        hash = "sha256-8zzpWFAK4kiQrz2qrLAumL6dvKOL31BgZ4PEdZIr1Ws=";
      };
    };

    loaders = fabricAndNeoForge (
      loader: other: {
        withLoomCache = true;
        gradleInstallFlags = [ ":${loader}:assemble" ];
        postPatch = ''
          sed -i "/^include('${other}')$/d" settings.gradle
        '';
        jarDir = "${loader}/build/libs";
      }
    );
  };
}
