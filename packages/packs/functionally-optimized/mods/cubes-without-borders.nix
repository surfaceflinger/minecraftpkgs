{
  config,
  lib,
  mods,
  ...
}:

{
  mods = { inherit (mods) cubes-without-borders; };

  files."config/cwb.json" = {
    enable = lib.mkDefault (config.mods.cubes-without-borders != null);
    settings = {
      preferredFullscreenMode = "ON";
      pauseOnLostFocusDuringMultiplayer = false;
      linux.preferredFullscreenMode = "BORDERLESS";
      macos.useScaledFramebuffer = false;
    };
  };
}
