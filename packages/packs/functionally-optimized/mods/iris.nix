{
  config,
  lib,
  mods,
  ...
}:

{
  mods = { inherit (mods) iris; };

  files."config/iris.properties" = {
    enable = lib.mkDefault (config.mods.iris != null);
    settings = {
      disableUpdateMessage = true;
      maxShadowRenderDistance = 6;
      enableShaders = false;
    };
  };
}
