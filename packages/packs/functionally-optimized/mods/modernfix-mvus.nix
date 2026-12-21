{
  config,
  lib,
  mods,
  ...
}:

{
  mods = { inherit (mods) modernfix-mvus; };

  files."config/modernfix-mixins.properties" = {
    enable = lib.mkDefault (config.mods.modernfix-mvus != null);
    side = "both";
    settings = {
      "mixin.feature.branding" = false;
      "mixin.feature.measure_time" = false;
      "mixin.feature.remove_telemetry" = false;
      "mixin.feature.snapshot_easter_egg" = false;
    };
  };
}
