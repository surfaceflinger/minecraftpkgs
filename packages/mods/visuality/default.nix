{ fetchFromGitHub, lib }:

{
  common = {
    license = lib.licenses.mit;
    purpose = [ "client" ];
    fabricApiVersion = "0.166.2+26.3";
  };

  versions."26.3" = {
    common = {
      version = "0.7.15+26.3";
      src = fetchFromGitHub {
        owner = "PinkGoosik";
        repo = "visuality";
        tag = "0.7.15+26.3";
        hash = "sha256-amsT8xaZZ+eJOt0QtKzaD+Ap1H2MGaCuFclzFlTv5Sk=";
      };
    };

    loaders.fabric = {
      postPatch = ''
        sed -i 's/^fabric_api = .*/fabric_api = 0.166.2+26.3/' gradle.properties
      '';
    };
  };
}
