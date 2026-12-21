{
  config,
  datapacks,
  lib,
  mods,
  ...
}:

let
  hasMatcha = (config.resourcepacks.matcha-flavoured or null) != null;
in
{
  mods = {
    inherit (mods)
      cloth-config
      cultural-delights
      delight-lib
      ecologics
      fabric-api
      fabric-language-kotlin
      farmers-delight-refabricated
      more-delight
      naturalist
      rustic-delight
      streams-reflowing
      ubes-delight
      ;
  };

  datapacks = {
    inherit (datapacks) continents;
  }
  // lib.optionalAttrs hasMatcha {
    inherit (datapacks)
      cultural-matcha
      matchas-delight
      matchologics
      more-matchas-delight
      naturalist-matcha
      rustic-matcha
      ubes-matcha
      ;
  };
}
