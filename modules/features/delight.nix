{
  config,
  datapacks,
  lib,
  mods,
  ...
}:

let
  hasMatcha = (config.datapacks.matcha-flavoured or null) != null;
  compatibility = {
    cultural-matcha = "cultural-delights";
    matchas-delight = "farmers-delight-refabricated";
    matchologics = "ecologics";
    more-matchas-delight = "more-delight";
    naturalist-matcha = "naturalist";
    rustic-matcha = "rustic-delight";
    ubes-matcha = "ubes-delight";
  };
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

  datapackRequirements = lib.mapAttrs (
    _: mod: [ mod ] ++ (config.datapackRequirements.matcha-flavoured or [ ])
  ) compatibility;
  datapacks = {
    inherit (datapacks) continents;
  }
  // lib.mapAttrs (name: _: lib.mkIf hasMatcha datapacks.${name}) compatibility;
}
