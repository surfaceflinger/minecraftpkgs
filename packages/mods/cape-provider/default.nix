{ fetchFromGitHub, lib }:

{
  common = {
    license = lib.licenses.lgpl21Plus;
    purpose = [ "client" ];
    fabricApiVersion = "0.166.2+26.3";
  };

  versions."26.3".loaders.fabric = {
    version = "6.0.0";
    src = fetchFromGitHub {
      owner = "litetex-oss";
      repo = "mcm-cape-provider";
      tag = "v6.0.0";
      hash = "sha256-+eT0gurCXUQRElKEy6KvkfGRC1mNmoylCa3FOioNxGU=";
    };
    postPatch = ''
      sed -i 's/^fabric_api_version=.*/fabric_api_version=0.166.2+26.3/' gradle.properties
    '';
  };
}
