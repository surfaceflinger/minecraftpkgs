{ fetchurl, lib }:

{
  common = {
    license = lib.licenses.cc-by-nc-sa-40;
  };

  versions."26.3" = {
    version = "2";
    src = fetchurl {
      url = "https://raw.githubusercontent.com/bungasynek/Synek-s-Datapacks/cbe08d46249a5aa8c8517966a5d8340b784ff32b/MoreMatchaDelight/MoreMatchaDelight.zip";
      hash = "sha256-EsF1ae915Qh/8UhDjoGD9JGWqdrkpUqsBsvtmHRUbXg=";
    };
  };
}
