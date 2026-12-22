{
  files."config/cwb.json" = {
    mod = "cubes-without-borders";
    settings = {
      preferredFullscreenMode = "ON";
      pauseOnLostFocusDuringMultiplayer = false;
      linux.preferredFullscreenMode = "BORDERLESS";
      macos.useScaledFramebuffer = false;
    };
  };
}
