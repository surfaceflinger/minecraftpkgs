{ fetchFromGitHub, lib }:

{
  common = {
    license = lib.licenses.cc-by-nc-sa-40;
  };

  versions."26.3" = {
    version = "1.12.10";
    src = fetchFromGitHub {
      # Mirror fork; upstream kleiwright/matcha-flavoured returns 404.
      owner = "galact1cdev";
      repo = "matcha-flavoured";
      rev = "61e8de50bb6cb36c67291c430a915cc138a5dc1d"; # 1.12.10: main
      hash = "sha256-rV3mUVmLlryxhZQST8SIK0MnyVS8NLCu98H56ANJSbg=";
    };
    subdir = "MF_resourcepack";
    licenseFile = "LICENSE";
    postPatch = ''
      mv assets/minecraft/textures/colormap/{Dry_foliage,dry_foliage}.png
    '';
  };
}
