{ fetchurl, lib }:

{
  common = {
    license = lib.licenses.cc-by-nc-sa-40;
  };

  versions."26.3" = {
    version = "1.1.1";
    src = fetchurl {
      url = "https://raw.githubusercontent.com/bungasynek/Synek-s-Datapacks/cbe08d46249a5aa8c8517966a5d8340b784ff32b/Matchologics/Matchologics.zip";
      hash = "sha256-ZsSfF+PzF2XnWGIOK/fvf1WeSt6dZWWFazwRI+IoVU4=";
    };
  };
}
