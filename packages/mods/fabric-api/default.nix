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
    version = "0.169.0+26.3";
    src = fetchFromGitHub {
      owner = "FabricMC";
      repo = "fabric-api";
      tag = "0.169.0+26.3";
      hash = "sha256-VRWxYpUil76mWMAD2vAt6YRzpu6u5IkF/1JiWhW3gfk=";
    };
    postInstall = ''
      mkdir -p $out/share/java
      find . -path '*/build/libs/*.jar' -not -name '*-sources.jar' -not -name '*-javadoc.jar' -not -name '*-raw.jar' -not -path './build-logic/*' -exec cp {} $out/share/java/ \;
    '';
  };
}
