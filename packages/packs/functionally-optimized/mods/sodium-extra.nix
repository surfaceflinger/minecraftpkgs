{
  config,
  lib,
  mods,
  ...
}:

{
  mods = { inherit (mods) sodium-extra; };

  files."config/sodium-extra-options.json" = {
    enable = lib.mkDefault (config.mods.sodium-extra != null);
    settings = {
      extra_settings.reduce_resolution_on_mac = false;
    };
  };
}
