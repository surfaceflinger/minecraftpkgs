{ fetchFromGitHub, lib }:

{
  common = {
    license = lib.licenses.cc-by-nc-sa-40;
  };

  versions."26.3" = {
    version = "1.3";
    src = fetchFromGitHub {
      owner = "bungasynek";
      repo = "Synek-s-Datapacks";
      rev = "cbe08d46249a5aa8c8517966a5d8340b784ff32b"; # 26.3: main
      hash = "sha256-Y3HXzCFDEq0AHpUbEaECk70mGGA2bBLoj/gn7rG75GA=";
    };
    subdir = "NaturalMatcha/26.3";
    # Naturalist's cake recipe advancement references minecraft:cake, which Matcha Flavoured removes.
    postPatch = ''
      sed -i 's#/pumpkin_pie\\\\\.json#/(cake|pumpkin_pie)\\\\.json#' pack.mcmeta
    '';
  };
}
