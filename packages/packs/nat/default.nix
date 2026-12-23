{
  config,
  modpackModules,
  mods,
  lib,
  ...
}:

let
  override = lib.mkOverride 90;
in
{
  imports = [
    modpackModules.functionally-optimized
    modpackModules.max-graphics
  ];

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
    controlify = override null;
  };

  # mru is only pulled in here as a dependency of client-only Sounds.
  serverMods.mru = lib.mkDefault null;

  prism = {
    minMemory = 8192;
    maxMemory = 8192;
    jvmArgs = [ "-XX:+UseZGC" ];
    wrapperCommand = "mangohud";
    enableGamemode = true;
    useDiscreteGpu = true;
  };

  servers = [
    {
      name = "Hypixel 1.8.x";
      ip = "eu.hypixel.net";
      viaFabricPlus.forcedVersion = "1.8.x";
    }
    {
      name = "Hypixel";
      ip = "play.hypixel.net";
    }
    {
      name = "Cytooxien";
      ip = "cytooxien.net";
      resourcePack = "enabled";
    }
    {
      name = "CyloneMC";
      ip = "cylonemc.net";
      resourcePack = "enabled";
      viaFabricPlus.forcedVersion = "26.2";
    }
    {
      name = "Hielke Maps";
      ip = "play.hielkemaps.com";
      resourcePack = "enabled";
    }
    {
      name = "Hoplite";
      ip = "hoplite.gg";
      resourcePack = "enabled";
    }
    {
      name = "Hollow Cube";
      ip = "play.hollowcube.net";
      resourcePack = "enabled";
    }
    {
      name = "Minr";
      ip = "zero.minr.org";
    }
  ];

  files = {
    "config/cwb.json".settings.preferredFullscreenMode = override "EXCLUSIVE";

    "config/sodium-extra-options.json".settings.extra_settings = {
      show_fps = true;
      show_f_p_s_extended = true;
      show_coords = true;
      cloud_height_override = true;
      cloud_height = 319;
      steady_debug_hud = true;
    };

    "options.txt".settings = {
      # Frame cap, renderer & fullscreen
      enableVsync = false;
      exclusiveFullscreen = true;
      guiScale = override 2;
      maxFps = 250;
      preferredGraphicsBackend = "\"vulkan\"";

      # Audio
      directionalAudio = true;
      soundCategory_master = 0.294558;
      soundCategory_music = 0.0;

      # Controls, accessibility & Iris keybinds
      mouseSensitivity = 0.2535211267605634;
      onboardAccessibility = override false;
      showSubtitles = true;
      toggleSprint = true;
      "key_key.togglePerspective" = "key.keyboard.z";
      "key_iris.keybind.reload" = override "key.keyboard.r";
      "key_iris.keybind.shaderPackSelection" = override "key.keyboard.i";
      "key_iris.keybind.toggleShaders" = override "key.keyboard.k";
    };
  };
}
