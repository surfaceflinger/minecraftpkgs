{
  config,
  lib,
  mods,
  ...
}:

{
  mods = { inherit (mods) rrls; };

  files."config/rrls.toml" = {
    enable = lib.mkDefault (config.mods.rrls != null);
    settings = {
      global = {
        hideOverlays = "RELOADING";
        blockOverlay = false;
        miniRender = true;
        enableScissor = false;
      };
      splash = {
        animationSpeed = 500.0;
        type = "PROGRESS";
        rgbProgress = false;
        reloadText = "Edit in config!";
      };
      other = {
        earlyPackStatusSend = false;
        resetResources = true;
        reInitScreen = true;
        doubleLoad = "FORCE_LOAD";
      };
      platform.skipForgeOverlay = false;
      interpolation = {
        interpolateProgress = false;
        interpolateAtEnd = true;
        ease = "INOUTQUINT";
      };
    };
  };
}
