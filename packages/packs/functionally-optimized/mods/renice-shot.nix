{
  config,
  lib,
  mods,
  ...
}:

{
  mods = { inherit (mods) renice-shot; };

  files."config/renice-shot.properties" = {
    enable = lib.mkDefault (config.mods.renice-shot != null);
    settings = {
      custom_file_name = "%time%_4K";
      hide_hud = false;
      override_screenshot_key = false;
      save_file = true;
      disable_gui_scaling = false;
      width = 3840;
      height = 2160;
      delay = 3;
      file_format = "PNG";
    };
  };
}
