{ fetchFromGitHub, lib }:

{
  common = {
    license = lib.licenses.mit;
  };

  versions."26.3" = {
    version = "7.1";
    src = fetchFromGitHub {
      owner = "bungasynek";
      repo = "Synek-s-Datapacks";
      rev = "1d00b6748cc4d7d49f195b055cce9c3764f3abb6"; # 7.1: main
      hash = "sha256-QBY9SNN61FZw2MZFX7Ti8vAosMle43KMLlh/7+Zzi2c=";
    };
    subdir = "SCMRP";
    licenseFile = "LICENSE";
  };
}
