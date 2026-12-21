{
  config,
  lib,
  mods,
  ...
}:

{
  mods = { inherit (mods) bettergrassify; };

  files."config/bettergrass.json" = {
    enable = lib.mkDefault (config.mods.bettergrassify != null);
    settings = {
      general.betterGrassMode = "OFF";
    };
  };
}
