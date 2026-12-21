{
  fetchFromGitHub,
  gradle_9_7,
  lib,
}:

{
  common = {
    license = lib.licenses.mit;
    purpose = [ "client" ];
    fabricApiVersion = "0.166.2+26.3";
  };

  versions."26.3".loaders.fabric = {
    version = "0.3.3";
    src = fetchFromGitHub {
      owner = "PigCart";
      repo = "cosy-critters";
      tag = "v0.3.3";
      hash = "sha256-ea+FnUFGyB4qVyaNNkZvKmSwOryjc1tJT/OneyIFtyA=";
    };
    gradle = gradle_9_7;
    withStonecutter = true;
    gradleInstallFlags = [ ":26.3-fabric:assemble" ];
    patches = [ ./patches/fabric.patch ];
    jarDir = "versions/26.3-fabric/build/libs";
  };
}
