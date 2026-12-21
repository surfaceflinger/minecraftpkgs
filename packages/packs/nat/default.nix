{
  config,
  mods,
  lib,
  ...
}:

{
  imports = [ ../functionally-optimized ];

  name = "nat";
  version = "1.0.0";
  notes = "nat (extends Functionally Optimized for Minecraft ${config.minecraftVersion})";

  mods = {
    inherit (mods)
      mru
      scalablelux
      sounds
      viafabricplus
      ;
    controlify = lib.mkForce null;
  };

  # mru is only pulled in here as a dependency of client-only Sounds.
  serverMods.mru = lib.mkDefault null;

  files = {
    "config/bettergrass.json".settings = {
      general = {
        betterGrassMode = lib.mkForce "FANCY";
        resourcePackCompatibilityMode = true;
      };
      betterSnow.betterSnowMode = "LAMBDA";
    };

    "config/cwb.json".settings = {
      preferredFullscreenMode = lib.mkForce "EXCLUSIVE";
      linux.preferredFullscreenMode = lib.mkForce "EXCLUSIVE";
    };

    "config/iris.properties".settings = {
      maxShadowRenderDistance = lib.mkForce 32;
    };

    "config/lambdynlights.toml".settings = {
      mode = lib.mkForce "fancy";
      light_sources = {
        water_sensitive_check = lib.mkForce true;
        block_entities = lib.mkForce true;
        entities = lib.mkForce true;
      };
    };

    "config/sodium-extra-options.json".settings.extra_settings = {
      show_fps = true;
      show_f_p_s_extended = true;
      show_coords = true;
      cloud_height_override = true;
      cloud_height = 319;
      steady_debug_hud = true;
    };

    "options.txt".settings = {
      # Maxed fancy graphics
      ao = true;
      biomeBlendRadius = lib.mkForce 7;
      cloudRange = lib.mkForce 128;
      cutoutLeaves = lib.mkForce true;
      entityDistanceScaling = lib.mkForce 5.0;
      entityShadows = lib.mkForce true;
      graphicsPreset = lib.mkForce "\"fancy\"";
      improvedTransparency = true;
      maxAnisotropyBit = 4;
      mipmapLevels = lib.mkForce 4;
      particles = lib.mkForce 0;
      renderClouds = lib.mkForce "\"true\"";
      renderDistance = lib.mkForce 32;
      textureFiltering = lib.mkForce 2;
      vignette = true;
      weatherRadius = lib.mkForce 10;

      # Frame cap & fullscreen
      enableVsync = false;
      exclusiveFullscreen = true;
      guiScale = lib.mkForce 2;
      maxFps = 250;

      # Audio
      directionalAudio = true;
      soundCategory_master = 0.294558;
      soundCategory_music = 0.0;

      # Controls, accessibility & Iris keybinds
      mouseSensitivity = 0.2535211267605634;
      onboardAccessibility = lib.mkForce false;
      showSubtitles = true;
      toggleSprint = true;
      "key_iris.keybind.reload" = lib.mkForce "key.keyboard.r";
      "key_iris.keybind.shaderPackSelection" = lib.mkForce "key.keyboard.i";
      "key_iris.keybind.toggleShaders" = lib.mkForce "key.keyboard.k";
    };
  };
}
