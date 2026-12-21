{
  config,
  lib,
  mods,
  ...
}:

{
  mods = { inherit (mods) lambdynamiclights; };

  files."config/lambdynlights.toml" = {
    enable = lib.mkDefault (config.mods.lambdynamiclights != null);
    settings = {
      mode = "fastest";
      light_sources = {
        water_sensitive_check = false;
        block_entities = false;
        entities = false;
        self = true;
        tnt = "simple";
        creeper = "simple";
      };
    };
  };
}
