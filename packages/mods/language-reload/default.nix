{ fetchFromGitHub, lib }:

{
  common = {
    license = lib.licenses.mit;
    purpose = [ "client" ];
    fabricApiVersion = "0.166.2+26.3";
  };

  versions."26.3".loaders.fabric = {
    version = "1.7.8+26.3";
    src = fetchFromGitHub {
      owner = "Jerozgen";
      repo = "LanguageReload";
      tag = "1.7.8+26.3";
      hash = "sha256-oRgkR9JAvcG4EH9xzT2SlxGiaIqB4P7Nf8dWQXOmhtk=";
    };
    postPatch = ''
      sed -i 's/^fabric_api_version=.*/fabric_api_version=0.166.2+26.3/' gradle.properties
    '';
  };
}
