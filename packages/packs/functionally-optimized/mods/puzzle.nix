{
  config,
  lib,
  mods,
  ...
}:

{
  mods = { inherit (mods) puzzle; };

  # Puzzle bundles MidnightLib.
  files."config/midnightlib.json" = {
    enable = lib.mkDefault (config.mods.puzzle != null);
    settings = {
      config_screen_list = "FALSE";
    };
  };
}
