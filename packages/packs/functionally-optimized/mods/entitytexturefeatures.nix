{
  config,
  lib,
  mods,
  ...
}:

{
  mods = { inherit (mods) entitytexturefeatures; };

  files."config/entity_texture_features.json" = {
    enable = lib.mkDefault (config.mods.entitytexturefeatures != null);
    settings = {
      illegalPathSupportMode = "None";
      skinFeaturesEnabled = false;
      skinFeaturesEnableTransparency = false;
      hideConfigButton = true;
      configButtonLoc = "OFF";
    };
  };
}
