{
  config,
  lib,
  mods,
  ...
}:

{
  mods = { inherit (mods) main-menu-credits; };

  # Unmanaged: main menu credits should track pack version updates.
  files."config/isxander-main-menu-credits.json" = {
    enable = lib.mkDefault (config.mods.main-menu-credits != null);
    managed = false;
    settings = {
      main_menu.bottom_right = [ { text = "${config.name} ${config.version}"; } ];
      pause_menu.bottom_right = [
        {
          translate = "fo.pauseMenu.e4mc";
          fallback = "Play together in singleplayer via %s";
          color = "dark_gray";
          "with" = [ { translate = "options.worldOptions.button"; } ];
        }
        {
          translate = "fo.pauseMenu.renice-shot";
          fallback = "Take 4K screenshots with F9";
          color = "dark_gray";
          strikethrough = false;
        }
      ];
    };
  };
}
