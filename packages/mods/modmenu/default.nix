{ fetchFromGitHub, lib }:

{
  common = {
    license = lib.licenses.mit;
    purpose = [ "client" ];
    fabricApiVersion = "0.166.2+26.3";
  };

  versions."26.3".loaders.fabric = {
    version = "21.0.3";
    src = fetchFromGitHub {
      owner = "TerraformersMC";
      repo = "ModMenu";
      tag = "v21.0.3";
      hash = "sha256-UN+aU0WjYyoV+ELW9PzY+FgoGlDem3Wv/KIDDaasQyY=";
    };
    patches = [ ./patches/offline-build.patch ];
    postPatch = ''
      sed -i 's/^fabric_version=.*/fabric_version=0.166.2+26.3/' gradle.properties
    '';
  };
}
