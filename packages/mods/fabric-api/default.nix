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
    version = "0.169.4+26.3";
    src = fetchFromGitHub {
      owner = "FabricMC";
      repo = "fabric-api";
      tag = "0.169.4+26.3";
      hash = "sha256-yz6OP5HYdC6DMFtlTyQkeWHxosgMs0mFaDCDBSPB2zc=";
    };
    postInstall = ''
      mkdir -p $out/share/java
      find . -path '*/build/libs/*.jar' -not -name '*-sources.jar' -not -name '*-javadoc.jar' -not -name '*-raw.jar' -not -path './build-logic/*' -exec cp {} $out/share/java/ \;
    '';
  };
}
