{ fetchurl, lib }:

{
  common = {
    license = lib.licenses.cc-by-nc-sa-40;
  };

  versions."26.3" = {
    version = "1.7.3";
    src = fetchurl {
      url = "https://raw.githubusercontent.com/bungasynek/Synek-s-Datapacks/cbe08d46249a5aa8c8517966a5d8340b784ff32b/MatchaDelight/MatchaDelight.zip";
      hash = "sha256-q3PNvzzdpleWxSfq8SP+j3dyWuMQiyWD3fMTCjqw/Ic=";
    };
  };
}
