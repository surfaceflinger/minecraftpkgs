{ fetchFromGitHub, lib }:

{
  common = {
    license = lib.licenses.gpl3Only;
    purpose = [ "client" ];
  };

  versions."26.3" = {
    common = {
      version = "1.9.2";
      src = fetchFromGitHub {
        owner = "fxmorin";
        repo = "moreculling";
        tag = "v1.9.2";
        hash = "sha256-JFF9Ai1RO5h3z/hRXBDgm9vT+y0Kbb6w0oRyW4E1lzo=";
      };
    };

    loaders = {
      fabric = {
        withNeoFormCache = true;
        gradleInstallFlags = [ ":fabric:assemble" ];
        postPatch = ''
          sed -i "/^include('neoforge')$/d" settings.gradle
          sed -i 's/^cloth_config_version=.*/cloth_config_version=26.3.172/' gradle.properties
        '';
        jarDir = "fabric/build/libs";
      };

      neoforge = {
        gradleInstallFlags = [ ":neoforge:assemble" ];
        postPatch = ''
          sed -i "/^include('fabric')$/d" settings.gradle
          sed -i 's/^cloth_config_version=.*/cloth_config_version=26.3.172/' gradle.properties
        '';
        jarDir = "neoforge/build/libs";
      };
    };
  };
}
