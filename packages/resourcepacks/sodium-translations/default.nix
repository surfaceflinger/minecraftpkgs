{ fetchFromGitHub, lib }:

{
  common = {
    license = lib.licenses.mit;
  };

  versions."26.3" = {
    version = "9.5.0";
    src = fetchFromGitHub {
      owner = "Madis0";
      repo = "sodium-fabric-translations";
      tag = "v9.5.0";
      hash = "sha256-L5G3rI1WtkLVeGtbkGmTVOzhqfyucEyqtdRbYnBIhEQ=";
    };
    subdir = "Sodium Translations";
    licenseFile = "LICENSE.md";
  };
}
