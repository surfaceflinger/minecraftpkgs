{
  config,
  mods,
  lib,
  ...
}:

{
  imports = [
    ../functionally-optimized
    ../../../modules/features/max-graphics.nix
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
    controlify = lib.mkForce null;
  };

  # mru is only pulled in here as a dependency of client-only Sounds.
  serverMods.mru = lib.mkDefault null;

  prism = {
    minMemory = 8192;
    maxMemory = 8192;
    jvmArgs = [
      "-Dlog4j2.formatMsgNoLookups=true"
      "-XX:+UseZGC"
      "-DPREFER_WAYLAND=true"
    ];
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
      name = "Hypixel 26.2";
      ip = "play.hypixel.net";
      viaFabricPlus.forcedVersion = "26.3";
    }
    {
      name = "meli craft";
      ip = "158.220.120.183:8080";
    }
    {
      name = "Cytooxien";
      ip = "cytooxien.net";
      resourcePack = "enabled";
    }
    {
      name = "cylonemc.net";
      ip = "cylonemc.net";
      resourcePack = "enabled";
      viaFabricPlus.forcedVersion = "26.2";
    }
    {
      name = "Hielke maps";
      ip = "play.hielkemaps.com";
      resourcePack = "enabled";
      viaFabricPlus.forcedVersion = "26.3";
    }
    {
      name = "hoplite";
      ip = "hoplite.gg";
      resourcePack = "enabled";
    }
    {
      name = "Hollowcube";
      ip = "play.hollowcube.net";
      resourcePack = "enabled";
    }
    {
      name = "Minr";
      ip = "zero.minr.org";
    }
  ];

  files = {
    "config/cwb.json".settings = {
      preferredFullscreenMode = lib.mkForce "EXCLUSIVE";
      linux.preferredFullscreenMode = lib.mkForce "EXCLUSIVE";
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
