{
  config,
  lib,
  mods,
  ...
}:

{
  imports = [ ../../../modules/features/matcha-flavoured.nix ];

  name = lib.mkDefault "Matcha";
  version = lib.mkDefault "1.0.0";
  notes = lib.mkDefault "Matcha Flavoured pack for Minecraft ${config.minecraftVersion}";
  minecraftVersion = lib.mkDefault "26.3";
  loader = lib.mkDefault "fabric";

  mods = { inherit (mods) fabric-api; };
}
