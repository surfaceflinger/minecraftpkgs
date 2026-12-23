{ fetchFromGitHub, lib }:

let
  rev = "000cd25e19f8e563b9b2392f483f22c5b78c0d43"; # 3.6.1: Release 3.6.1, no tags
in
{
  common = {
    license = [
      {
        fullName = "GNU General Public License v3 or later with the Minecraft linking exception";
        shortName = "GPL-3.0-or-later with Minecraft linking exception";
        url = "https://github.com/Legacy-Visuals-Project/Skyboxify/blob/${rev}/LICENSE";
        free = true;
      }
      lib.licenses.mit # ORIGINAL_LICENSE
    ];
    purpose = [ "client" ];
  };

  versions."26.3".loaders.fabric = {
    version = "3.6.1";
    licenseFiles = [
      "LICENSE"
      "ORIGINAL_LICENSE"
    ];
    src = fetchFromGitHub {
      owner = "Legacy-Visuals-Project";
      repo = "Skyboxify";
      inherit rev;
      hash = "sha256-TDDvHpLTjrF1Je04TbpYZ3yIBplrXJCM3KriDjc1onU=";
    };
    withStonecutter = true;
    gradleInstallFlags = [ ":26.3-fabric:build" ];
    patches = [ ./patches/fabric.patch ];
    jarDir = "versions/26.3-fabric/build/libs";
  };
}
