{ fetchFromGitHub, lib }:

{
  common = {
    license = lib.licenses.mit;
    purpose = [
      "client"
      "server"
    ];
    fabricApiVersion = "0.166.2+26.3";
  };

  versions."26.3" = {
    common = {
      version = "1.7.0";
      src = fetchFromGitHub {
        owner = "PhantomWing";
        repo = "RusticDelight";
        tag = "1.7.0+fabric-26.3";
        hash = "sha256-Y0iDSJvqCHxSJZQscrg2WrFjPpvslx99tKJsLKywKys=";
      };
    };

    loaders.fabric = {
      postPatch = ''
        sed -i 's/^fabric_api_version *=.*/fabric_api_version=0.166.2+26.3/' gradle.properties
      '';
    };
  };
}
