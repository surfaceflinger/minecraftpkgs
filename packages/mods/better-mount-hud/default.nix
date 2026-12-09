{ fetchFromGitHub, lib }:

{
  common = {
    license = lib.licenses.gpl3Only;
    purpose = [ "client" ];
    fabricApiVersion = "0.166.2+26.3";
  };

  versions."26.3".loaders.fabric = {
    version = "1.3.1";
    src = fetchFromGitHub {
      owner = "Lortseam";
      repo = "better-mount-hud";
      rev = "e57dceee3435eb70ab4638a8cf90b62120326470"; # 1.3.1: 26.3 release reuses the 26.2 source
      hash = "sha256-bh84YsGhO7R/jspbQeJ9C4xFD0sVf6HPXpDEg6zySgw=";
    };
    postPatch = ''
      sed -i 's/^minecraft_version=.*/minecraft_version=26.3/; s/^fabric_api_version=.*/fabric_api_version=0.166.2+26.3/' gradle.properties
    '';
  };
}
