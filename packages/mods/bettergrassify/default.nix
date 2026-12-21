{
  fetchFromGitHub,
  gradle_9_7,
  lib,
}:

{
  common = {
    license = lib.licenses.asl20;
    purpose = [ "client" ];
    fabricApiVersion = "0.166.2+26.3";
  };

  versions."26.3".loaders.fabric = {
    version = "1.8.8+fabric.26.3";
    src = fetchFromGitHub {
      owner = "UltimatChamp";
      repo = "BetterGrassify";
      tag = "1.8.8+fabric.26.3";
      hash = "sha256-zWo5IwJwkZhbkOJNsoM1rj2MnJ7bS9lXbU0Uxz6wCXI=";
    };
    gradle = gradle_9_7;
    withStonecutter = true;
    gradleInstallFlags = [ ":26.3:build" ];
    patches = [ ./patches/fabric.patch ];
    jarDir = "versions/26.3/build/libs";
  };
}
