{ fetchFromGitHub, lib }:

{
  common = {
    license = lib.licenses.asl20;
    purpose = [
      "client"
      "server"
    ];
  };

  versions."26.3".loaders.fabric = {
    version = "0.170.0+26.3";
    src = fetchFromGitHub {
      owner = "FabricMC";
      repo = "fabric-api";
      tag = "0.170.0+26.3";
      hash = "sha256-ZIzU6YG84kIv3TSGNpnJtcSbVKE1AwdNrg5cF5k5WvQ=";
    };
    postPatch = ''
      sed -i 's/: "local";/: project.findProperty("minecraft_version").toString();/' build-logic/src/main/java/net/fabricmc/fabric/impl/build/FabricApiBuildUtils.java
    '';
  };
}
