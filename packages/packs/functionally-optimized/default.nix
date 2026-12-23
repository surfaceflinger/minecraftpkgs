{
  config,
  mods,
  options,
  resourcepacks,
  lib,
  ...
}:

let
  modNames = map (f: lib.removeSuffix ".nix" f) (
    builtins.attrNames (
      lib.filterAttrs (n: t: t == "regular" && lib.hasSuffix ".nix" n) (builtins.readDir ./mods)
    )
  );
  # Merging the full attrsOf option would force unrelated mod definitions.
  continuity =
    option:
    option.type.merge option.loc (
      map (
        def: def // { value = lib.filterAttrs (name: _: name == "continuity") def.value; }
      ) option.definitionsWithLocations
    );
  shared = (continuity options.mods).continuity or null;
  client = continuity options.clientMods;
  hasContinuity =
    if client ? continuity then
      client.continuity != null
    else
      shared != null && builtins.elem "client" (shared.meta.purpose or [ "client" ]);
in
{
  imports = map (n: ./mods + "/${n}.nix") modNames;

  name = lib.mkDefault "Functionally Optimized";
  version = lib.mkDefault "15.0.0";
  notes = lib.mkDefault "Functionally Optimized (Nix-built Fabulously Optimized clone for Minecraft ${config.minecraftVersion})";
  minecraftVersion = lib.mkDefault "26.3";
  loader = lib.mkDefault "fabric";

  # Mods with their own config live under ./mods/<mod>.nix.
  mods = lib.genAttrs modNames (n: mods.${n}) // {
    inherit (mods)
      # Core / server + client
      cloth-config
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

  extraResourcePacks = lib.optionals hasContinuity [
    "continuity:glass_pane_culling_fix"
    "continuity:default"
  ];

  files = {
    "config/fabric_loader_dependencies.json" = {
      settings = {
        version = 1;
        overrides = {
          minecraft."+recommends" = {
            ${config.name} = ">=${config.version}";
            minecraft = config.minecraftVersion;
            fabricloader = ">=${config.loaderVersion}";
          };
          polytone.recommends = { };
        };
      };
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
