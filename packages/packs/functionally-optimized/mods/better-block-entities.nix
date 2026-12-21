{
  config,
  lib,
  mods,
  ...
}:

{
  mods = { inherit (mods) better-block-entities; };

  files."config/BBEConfig.json" = {
    enable = lib.mkDefault (config.mods.better-block-entities != null);
    settings = {
      "bbe.config.storage.main" = [
        {
          option = "optimize.banner";
          value = false;
        }
      ];
      "bbe.config.storage.experimental" = [ ];
    };
  };
}
