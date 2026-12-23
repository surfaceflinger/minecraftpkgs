{ fetchFromGitHub, lib }:

{
  common = {
    license = lib.licenses.cc-by-nc-sa-40;
  };

  versions."26.3" = {
    version = "2";
    src = fetchFromGitHub {
      owner = "bungasynek";
      repo = "Synek-s-Datapacks";
      rev = "cbe08d46249a5aa8c8517966a5d8340b784ff32b"; # 26.3: main
      hash = "sha256-Y3HXzCFDEq0AHpUbEaECk70mGGA2bBLoj/gn7rG75GA=";
    };
    subdir = "MoreMatchaDelight";
    # The bundled archive contains version 1.2.
    postPatch = ''
      rm MoreMatchaDelight.zip
      # Minecraft 26.3 ignores singular item keys in inventory predicates.
      for file in data/moredelight/advancement/recipes/cooking/*.json; do
        jq '(.criteria.has_any_ingredient.conditions.items[] | select(has("item"))) |= (.items = .item | del(.item))' "$file" > "$file.tmp"
        mv "$file.tmp" "$file"
      done
    '';
  };
}
