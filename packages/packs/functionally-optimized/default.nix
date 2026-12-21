{
  config,
  mods,
  resourcepacks,
  lib,
  ...
}:

let
  rpZip = pkg: "file/${pkg.pname}-${pkg.version}.zip";
  modModules = map (f: ./mods + "/${f}") (
    builtins.attrNames (
      lib.filterAttrs (n: t: t == "regular" && lib.hasSuffix ".nix" n) (builtins.readDir ./mods)
    )
  );
in
{
  imports = modModules;

  name = lib.mkDefault "Functionally Optimized";
  version = lib.mkDefault "15.0.0";
  notes = lib.mkDefault "Functionally Optimized (Nix-built Fabulously Optimized clone for Minecraft ${config.minecraftVersion})";
  minecraftVersion = lib.mkDefault "26.3";
  loader = lib.mkDefault "fabric";

  # Mods with their own config live under ./mods/<mod>.nix.
  mods = {
    inherit (mods)
      # Core / server + client
      cloth-config
      configmanager
      fabric-api
      fabric-language-kotlin
      ferrite-core
      forge-config-api-port
      lithium
      mixintrace-reborn
      placeholder-api
      yacl
      # Client
      animatica-refabricated
      better-mount-hud
      continuity
      controlify
      crash-assistant
      e4mc
      entity-model-features
      entityculling
      immediatelyfast
      ixeris
      language-reload
      morechathistory
      optigui
      polytone
      skyboxify
      sodium
      zoomify
      ;
  };

  # e4mc is for opening singleplayer worlds to LAN, not dedicated servers.
  serverMods.e4mc = lib.mkDefault null;

  resourcepacks = {
    inherit (resourcepacks) chat-reporting-helper mod-menu-helper sodium-translations;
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
    # Unmanaged: Fabric Loader reads this before Config Manager starts and requires "version" first.
    "config/fabric_loader_dependencies.json" = {
      managed = false;
      text = ''
        {
          "version": 1,
          "overrides": ${
            builtins.toJSON {
              minecraft."+recommends" = {
                "Functionally Optimized" = ">=${config.version}";
                minecraft = config.minecraftVersion;
                fabricloader = ">=${config.loaderVersion}";
              };
              polytone.recommends = { };
            }
          }
        }
      '';
    };

    "debug-profile.json".settings = {
      custom = {
        "minecraft:system_specs" = "inOverlay";
        "minecraft:game_version" = "inOverlay";
        "sodium:debug_reduced" = "inOverlay";
        "minecraft:memory" = "inOverlay";
        "minecraft:simple_performance_impactors" = "inOverlay";
        "minecraft:entity_render_stats" = "inOverlay";
        "minecraft:fps" = "inOverlay";
        "iris:iris" = "inOverlay";
        "polytone:particle_hitboxes" = "never";
        "minecraft:particle_render_stats" = "inOverlay";
        "minecraft:player_section_position" = "inOverlay";
        "minecraft:3d_crosshair" = "inOverlay";
        "minecraft:tps" = "inOverlay";
        "immediatelyfast:immediatelyfast" = "inOverlay";
        "minecraft:chunk_render_stats" = "inOverlay";
        "minecraft:player_position" = "inOverlay";
      };
      DataVersion = 4671;
    };

    "options.txt".settings = {
      version = 5023;
      biomeBlendRadius = 1;
      cutoutLeaves = true;
      entityDistanceScaling = 0.75;
      entityShadows = false;
      graphicsPreset = "\"custom\"";
      prioritizeChunkUpdates = 0;
      textureFiltering = 0;
      mipmapLevels = 2;
      particles = 1;
      renderClouds = "\"fast\"";
      cloudRange = 32;
      renderDistance = 8;
      simulationDistance = 8;
      weatherRadius = 5;
      advancedItemTooltips = true;
      darkMojangStudiosBackground = true;
      guiScale = 3;
      joinedFirstServer = true;
      onboardAccessibility = true;
      operatorItemsTab = true;
      resourcePacks = [
        "vanilla"
        (rpZip resourcepacks.sodium-translations)
        (rpZip resourcepacks.chat-reporting-helper)
        (rpZip resourcepacks.mod-menu-helper)
        "continuity:glass_pane_culling_fix"
        "continuity:default"
      ];
      incompatibleResourcePacks = [ ];
      skipMultiplayerWarning = true;
      telemetryOptInExtra = false;
      tutorialStep = "none";
      "key_zoomify.key.zoom" = "key.keyboard.c";
      "key_zoomify.key.zoom.secondary" = "key.keyboard.unknown";
      "key_iris.keybind.reload" = "key.keyboard.unknown";
      "key_iris.keybind.toggleShaders" = "key.keyboard.unknown";
      "key_iris.keybind.shaderPackSelection" = "key.keyboard.unknown";
      "key_key.optigui.inspect" = "key.keyboard.unknown";
    };
  };
}
