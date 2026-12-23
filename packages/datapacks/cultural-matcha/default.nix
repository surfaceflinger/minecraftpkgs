{ fetchFromGitHub, lib }:

{
  common = {
    license = lib.licenses.cc-by-nc-sa-40;
  };

  versions."26.3" = {
    version = "1.2";
    src = fetchFromGitHub {
      owner = "bungasynek";
      repo = "Synek-s-Datapacks";
      rev = "cbe08d46249a5aa8c8517966a5d8340b784ff32b"; # 26.3: main
      hash = "sha256-Y3HXzCFDEq0AHpUbEaECk70mGGA2bBLoj/gn7rG75GA=";
    };
    subdir = "CulturalMatcha";
    # All entries in these shared tags come from More Delight or Rustic Delight.
    postPatch = ''
      for tag in data/c/tags/item/foods/{potato,vegetable}.json; do
        jq '.values |= map({id: ., required: false})' "$tag" > "$tag.tmp"
        mv "$tag.tmp" "$tag"
      done
    '';
  };
}
