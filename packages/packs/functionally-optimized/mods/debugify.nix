{
  config,
  lib,
  mods,
  ...
}:

{
  mods = { inherit (mods) debugify; };

  files."config/debugify.json" = {
    enable = lib.mkDefault (config.mods.debugify != null);
    side = "both";
    settings = {
      MC-577 = true;
      MC-90683 = true;
      MC-237493 = true;
      opt_out_updater = true;
      gameplay_fixes_in_multiplayer = false;
      default_disabled = true;
    };
  };
}
