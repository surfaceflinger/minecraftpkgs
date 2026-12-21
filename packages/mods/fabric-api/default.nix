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
    postInstall = ''
      mkdir -p $out/share/java
      find . -path '*/build/libs/*.jar' -not -name '*-sources.jar' -not -name '*-javadoc.jar' -not -name '*-raw.jar' -not -path './build-logic/*' -exec cp {} $out/share/java/ \;
    '';
  };
}
