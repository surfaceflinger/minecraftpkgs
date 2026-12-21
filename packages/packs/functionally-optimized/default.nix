{
  config,
  mods,
  resourcepacks,
  lib,
  ...
}:

let
  rpZip = pkg: "file/${pkg.pname}-${pkg.version}.zip";
in
{
  name = lib.mkDefault "Functionally Optimized";
  version = lib.mkDefault "15.0.0";
  notes = lib.mkDefault "Functionally Optimized (Nix-built Fabulously Optimized clone for Minecraft ${config.minecraftVersion})";
  minecraftVersion = lib.mkDefault "26.3";
  loader = lib.mkDefault "fabric";

  mods = {
    inherit (mods)
      # Core / server + client
      cloth-config
      configmanager
      debugify
      fabric-api
      fabric-language-kotlin
      ferrite-core
      forge-config-api-port
      lithium
      mixintrace-reborn
      modernfix-mvus
      placeholder-api
      yacl
      # Client
      animatica-refabricated
      better-block-entities
      better-mount-hud
      bettergrassify
      cape-provider
      continuity
      controlify
      crash-assistant
      cubes-without-borders
      dynamic-fps
      e4mc
      entity-model-features
      entityculling
      entitytexturefeatures
      fastquit
      immediatelyfast
      iris
      ixeris
      lambdynamiclights
      language-reload
      main-menu-credits
      modmenu
      morechathistory
      moreculling
      optigui
      paginatedadvancements
      polytone
      puzzle
      reeses-sodium-options
      renice-shot
      rrls
      skyboxify
      sodium
      sodium-extra
      sodium-shadowy-path-blocks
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

    # Unmanaged: main menu credits should track pack version updates.
    "config/isxander-main-menu-credits.json" = {
      managed = false;
      settings = {
        main_menu.bottom_right = [ { text = "${config.name} ${config.version}"; } ];
        pause_menu.bottom_right = [
          {
            translate = "fo.pauseMenu.e4mc";
            fallback = "Play together in singleplayer via %s";
            color = "dark_gray";
            "with" = [ { translate = "options.worldOptions.button"; } ];
          }
          {
            translate = "fo.pauseMenu.renice-shot";
            fallback = "Take 4K screenshots with F9";
            color = "dark_gray";
            strikethrough = false;
          }
        ];
      };
    };

    "config/BBEConfig.json".settings = {
      "bbe.config.storage.main" = [
        {
          option = "optimize.banner";
          value = false;
        }
      ];
      "bbe.config.storage.experimental" = [ ];
    };

    "config/PaginatedAdvancements.json5".settings = {
      PinningEnabled = false;
      ShowAdvancementIDInDebugTooltip = false;
      ShowDebugInfo = "ALWAYS";
      MaxCriterionEntries = 6;
      FadeOutBackgroundOnAdvancementHover = false;
      SaveLastSelectedTab = false;
      PinnedTabs = [ ];
      LastSelectedTab = "";
      SpacingBetweenHorizontalTabs = 4;
      SpacingBetweenPinnedTabs = 2;
    };

    "config/bettergrass.json".settings = {
      general.betterGrassMode = "OFF";
    };

    "config/cape-provider/config.json".settings = {
      activeProviderIds = [
        "minecraftcapes"
        "cosmetica"
        "optifine"
      ];
      useDefaultProvider = true;
      onlyLoadForSelf = false;
      enableElytraTexture = true;
      animatedCapesHandling = "ON";
      remoteCustomProviders = [ ];
      loadProvidersFromMods = true;
      loadSimpleLocalProvidersFromFilesystem = true;
      activateExternalProvidersOnInitialLoad = true;
      knownAutoActivatingProviderIdsFirstTimeMissing.mod-cape-provider = "+1000000000-12-31T23:59:59.999999999Z";
    };

    "config/cwb.json".settings = {
      preferredFullscreenMode = "ON";
      pauseOnLostFocusDuringMultiplayer = false;
      linux.preferredFullscreenMode = "BORDERLESS";
      macos.useScaledFramebuffer = false;
    };

    "config/debugify.json" = {
      side = "both";
      settings = {
        MC-577 = true;
        MC-90683 = true;
        MC-237493 = true;
        opt_out_updater = true;
        gameplay_fixes_in_multiplayer = false;
        default_disabled = true;
      };
    };

    "config/dynamic_fps.json".settings = {
      idle.condition = "none";
      battery_tracker.notifications = false;
      download_natives = false;
      states = {
        unfocused = {
          frame_rate_target = 30;
          run_garbage_collector = true;
        };
        invisible.run_garbage_collector = true;
        unplugged.frame_rate_target = -1;
      };
    };

    "config/entity_texture_features.json".settings = {
      illegalPathSupportMode = "None";
      skinFeaturesEnabled = false;
      skinFeaturesEnableTransparency = false;
      hideConfigButton = true;
      configButtonLoc = "OFF";
    };

    "config/fastquit.toml".settings = {
      renderSavingScreen = false;
      showToasts = false;
      showSavingTime = "FALSE";
      allowMultipleServers = false;
    };

    "config/iris.properties".settings = {
      disableUpdateMessage = true;
      maxShadowRenderDistance = 6;
      enableShaders = false;
    };

    "config/lambdynlights.toml".settings = {
      mode = "fastest";
      light_sources = {
        water_sensitive_check = false;
        block_entities = false;
        entities = false;
        self = true;
        tnt = "simple";
        creeper = "simple";
      };
    };

    "config/midnightlib.json".settings = {
      config_screen_list = "FALSE";
    };

    "config/modernfix-mixins.properties" = {
      side = "both";
      settings = {
        "mixin.feature.branding" = false;
        "mixin.feature.measure_time" = false;
        "mixin.feature.remove_telemetry" = false;
        "mixin.feature.snapshot_easter_egg" = false;
      };
    };

    "config/modmenu.json".settings = {
      sorting = "ascending";
      count_libraries = false;
      compact_list = false;
      count_children = true;
      mods_button_style = "shrink";
      game_menu_button_style = "insert";
      count_hidden_mods = false;
      mod_count_location = "title_screen";
      hide_mod_links = false;
      show_libraries = "false";
      hide_mod_license = true;
      hide_badges = true;
      hide_mod_credits = false;
      easter_eggs = false;
      random_java_colors = false;
      translate_names = true;
      translate_descriptions = true;
      update_checker = false;
      button_update_badge = false;
      update_channel = "release";
      quick_configure = true;
      modify_title_screen = true;
      modify_game_menu = true;
      hide_config_buttons = false;
      config_mode = false;
      disable_drag_and_drop = false;
      hidden_mods = [
        "minecraft"
        "tr7zw-api-parent"
        "net_lostluma_battery"
        "dynamic_fps_common"
        "codecui"
      ];
      hidden_configs = [ "" ];
      disable_update_checker = [ ];
    };

    "config/moreculling.toml".settings = {
      version = 1;
      enableSodiumMenu = true;
      dontCull = [ ];
      cloudCulling = true;
      signTextCulling = false;
      rainCulling = true;
      useBlockStateCulling = true;
      useCustomItemFrameRenderer = false;
      itemFrameMapCulling = true;
      useItemFrameLOD = true;
      itemFrameLODRange = 128;
      useItemFrame3FaceCulling = true;
      itemFrame3FaceCullingRange = 4.0;
      paintingCulling = true;
      leavesCullingMode = "CHECK";
      leavesCullingAmount = 2;
      includeMangroveRoots = true;
      endGatewayCulling = true;
      beaconBeamCulling = true;
      useOnModdedBlocksByDefault = true;
      modCompatibility.minecraft = true;
    };

    "config/reeses_sodium_options.json".settings = {
      enabled = true;
      tabHeaderIcons = true;
      tabHeaderVersionLabels = false;
      tabHeaderCollapseMode = "all_expanded";
      tabHeaders = true;
      collapseSinglePageGroups = true;
      collapsibleGroups = false;
      tooltipDelayMs = 500;
      tooltipOptionIds = false;
      colorThemes = true;
      themedHeadersAndLabels = true;
      themedTooltipBorders = true;
      reducedMotion = false;
      reverseCyclingControls = true;
      shiftScrollSliderAdjustments = true;
      searchResultLimit = 15;
      hideNonMatchingOptions = true;
      hideNonMatchingTabs = true;
      disabledOptionVisibility = "shown";
      focusBorderMode = "keyboard";
      controllerGuides = true;
      resetButtonOverlay = false;
      undoButtonOverlay = true;
      alwaysShowActionButtons = false;
    };

    "config/renice-shot.properties".settings = {
      custom_file_name = "%time%_4K";
      hide_hud = false;
      override_screenshot_key = false;
      save_file = true;
      disable_gui_scaling = false;
      width = 3840;
      height = 2160;
      delay = 3;
      file_format = "PNG";
    };

    "config/rrls.toml".settings = {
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

    "config/sodium-extra-options.json".settings = {
      extra_settings.reduce_resolution_on_mac = false;
    };

    "config/sodium-shadowy-path-blocks-options.json".settings = {
      shadowyness_percent = 85;
      only_affect_path_blocks = true;
      vanilla_path_block_lighting = true;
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
