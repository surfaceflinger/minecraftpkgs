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
      version = "26.09.16-26.3-fabric";
      src = fetchFromGitHub {
        owner = "axperty";
        repo = "moredelight";
        rev = "360e61172756e8b22d4d647753321002c7452d35"; # 26.09.16-26.3-fabric: 26.3-fabric head
        hash = "sha256-nrIhoAiashmo42+YNuSC16fn/pjtUmG4dNDa61rmYzw=";
      };
    };

    loaders.fabric = {
      postPatch = ''
        sed -i 's/^fabric_api_version *=.*/fabric_api_version=0.166.2+26.3/' gradle.properties
      '';
    };
  };
}
