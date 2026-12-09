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
      version = "0.4.15";
      src = fetchFromGitHub {
        owner = "ChefMooon";
        repo = "ubes-delight";
        rev = "b3b340e3c7ca759981c4915cfd2a775facfe2f4a"; # 26.3-0.4.15: 26.3.x-fabric head
        hash = "sha256-AfvcAf3C/7AR4i+D0XqMULzIipeh0SJPScNnaYzW9fM=";
      };
    };

    loaders.fabric = {
      postPatch = ''
        sed -i 's/^fabric_api_version *=.*/fabric_api_version=0.166.2+26.3/' gradle.properties
      '';
    };
  };
}
