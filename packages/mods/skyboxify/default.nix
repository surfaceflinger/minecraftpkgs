{ fetchFromGitHub, lib }:

{
  common = {
    license = lib.licenses.gpl3Only;
    purpose = [ "client" ];
  };

  versions."26.3".loaders.fabric = {
    version = "3.6.1";
    src = fetchFromGitHub {
      owner = "Legacy-Visuals-Project";
      repo = "Skyboxify";
      rev = "000cd25e19f8e563b9b2392f483f22c5b78c0d43"; # 3.6.1: Release 3.6.1, no tags
      hash = "sha256-TDDvHpLTjrF1Je04TbpYZ3yIBplrXJCM3KriDjc1onU=";
    };
    withStonecutter = true;
    gradleInstallFlags = [ ":26.3-fabric:build" ];
    patches = [ ./patches/fabric.patch ];
    jarDir = "versions/26.3-fabric/build/libs";
  };
}
