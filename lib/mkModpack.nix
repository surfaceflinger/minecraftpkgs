{
  lib,
  callPackage,
  legacyPackages,
  loaderPackages,
  modpackModules,
}:

let
  assets = callPackage ./modpack/assets.nix { };

  loaderIds = {
    fabric = {
      uid = "net.fabricmc.fabric-loader";
      key = "fabric-loader";
    };
    neoforge = {
      uid = "net.neoforged";
      key = "neoforge";
    };
    quilt = {
      uid = "org.quiltmc.quilt-loader";
      key = "quilt-loader";
    };
    forge = {
      uid = "net.minecraftforge";
      key = "forge";
    };
    ornithe = loaderIds.fabric;
    ploceus = loaderIds.fabric;
  };

  baseModule = callPackage ./modpack/module.nix {
    inherit legacyPackages loaderIds;
    inherit (assets) packFileName;
  };

  # Resolve and validate the loader package against loaderVersion and target Minecraft version.
  resolveLoader =
    cfg:
    let
      loader = loaderIds.${cfg.loader};
      hasMatchingLoaderPackage =
        cfg.loaderPackage != null && (cfg.loaderPackage.version or null) == cfg.loaderVersion;
      defaultLoaderPackage = loaderPackages.${loader.key} or null;
      # Fall back to the default loader package so .mrpack still checks NeoForge's target MC version when loaderPackage = null.
      resolvedLoaderPackage =
        if hasMatchingLoaderPackage then
          cfg.loaderPackage
        else if (defaultLoaderPackage.version or null) == cfg.loaderVersion then
          defaultLoaderPackage
        else
          null;
      canBundleLoader =
        hasMatchingLoaderPackage
        && builtins.elem cfg.loader [
          "fabric"
          "neoforge"
        ];
    in
    {
      inherit loader resolvedLoaderPackage canBundleLoader;
      requireBundledLoader =
        lib.assertMsg (cfg.loaderPackage != null)
          "modpack '${cfg.name}': .zip and .server require a loaderPackage; use .mrpack for an external loader"
        && lib.assertMsg hasMatchingLoaderPackage "modpack '${cfg.name}': loaderVersion ${cfg.loaderVersion} does not match ${cfg.loaderPackage.name} (${
          cfg.loaderPackage.version or "unknown version"
        })";
      requireMatchingMinecraftTarget =
        lib.assertMsg
          (
            cfg.loader != "neoforge"
            || resolvedLoaderPackage == null
            || (resolvedLoaderPackage.minecraftVersion or null) == cfg.minecraftVersion
          )
          "modpack '${cfg.name}': NeoForge ${cfg.loaderVersion} targets Minecraft ${
            resolvedLoaderPackage.minecraftVersion or "unknown"
          }, requested ${cfg.minecraftVersion}";
    };

  # Select mods, datapacks, and config files active on a single physical side ("client" or "server").
  selectSide =
    cfg: side: sideMods:
    let
      sharedModsForSide = lib.filterAttrs (
        _: pkg: builtins.elem side (pkg.meta.purpose or [ side ])
      ) cfg.mods;
      selectedMods = lib.filterAttrs (_: pkg: pkg != null) (sharedModsForSide // sideMods);

      shouldAutoInjectGlobalDatapacks =
        cfg.globalDatapacks.enable
        && cfg.globalDatapacks.package != null
        && !(sideMods ? global-datapacks)
        && !(cfg.mods ? global-datapacks);
      modsWithGlobalDatapacks =
        selectedMods
        // lib.optionalAttrs shouldAutoInjectGlobalDatapacks {
          global-datapacks = cfg.globalDatapacks.package;
        };

      # Evaluate datapackRequirements against modsWithGlobalDatapacks so a datapack can depend on
      # auto-injected global-datapacks, then drop global-datapacks if no datapacks remain active.
      datapacks = builtins.attrValues (
        lib.filterAttrs (
          name: pkg:
          pkg != null
          && lib.all (mod: builtins.hasAttr mod modsWithGlobalDatapacks) (
            cfg.datapackRequirements.${name} or [ ]
          )
        ) cfg.datapacks
      );
      mods = if datapacks == [ ] then selectedMods else modsWithGlobalDatapacks;

      isFileActiveOnSide =
        _: file:
        file.enable
        && (file.side == "both" || file.side == side)
        && (file.mod == null || builtins.hasAttr file.mod mods);
    in
    {
      inherit mods datapacks;
      files = lib.filterAttrs isFileActiveOnSide cfg.files;
    };

  clientExtraMods =
    cfg:
    lib.optionalAttrs (cfg.configManager.enable && !(cfg.mods ? configmanager)) {
      configmanager =
        if cfg.configManager.package != null then
          cfg.configManager.package
        else
          throw "modpack '${cfg.name}': no configmanager package exists for ${cfg.minecraftVersion}/${cfg.loader}";
    }
    // cfg.clientMods;

  mkPack =
    eval:
    let
      cfg = eval.config;
      loaderInfo = resolveLoader cfg;
      mkManifest = assets.mkManifest cfg loaderInfo.resolvedLoaderPackage;

      # Keep client and server selections separate and lazy so server evaluation never forces clientMods.
      client = selectSide cfg "client" (clientExtraMods cfg);
      server = selectSide cfg "server" cfg.serverMods;
      clientManifest = mkManifest "client" client;
      stageClientPayload = dest: ''
        cp -rL ${clientManifest.payload} "${dest}"
        chmod -R u+w "${dest}"
      '';

      mrpackWarning =
        "modpack '${cfg.name}' (.mrpack): the launcher fetches ${cfg.loader} ${cfg.loaderVersion} outside Nix; minecraftpkgs does not build that loader from source"
        + lib.optionalString loaderInfo.canBundleLoader "; use .zip to bundle the source-built loader";
    in
    {
      inherit (eval) config options;

      mrpack =
        assert loaderInfo.requireMatchingMinecraftTarget;
        lib.warn mrpackWarning (
          callPackage ./modpack/mrpack.nix {
            inherit cfg stageClientPayload;
            loaderKey = loaderInfo.loader.key;
            manifest = clientManifest;
          }
        );

      zip =
        assert loaderInfo.requireBundledLoader;
        assert loaderInfo.requireMatchingMinecraftTarget;
        callPackage ./modpack/prism.nix {
          inherit cfg stageClientPayload;
          inherit (loaderInfo.loader) uid;
          manifest = clientManifest;
        };

      server =
        assert loaderInfo.requireBundledLoader;
        assert loaderInfo.requireMatchingMinecraftTarget;
        callPackage ./modpack/server.nix {
          inherit cfg;
          inherit (server) datapacks;
          expectDatapacks =
            cfg.globalDatapacks.enable && server.datapacks != [ ] && server.mods ? global-datapacks;
          files = builtins.attrNames server.files;
          manifest = mkManifest "server" server;
        };

      extendModules = args: mkPack (eval.extendModules args);
    };
in
{
  modules,
  specialArgs ? { },
}:
mkPack (
  lib.evalModules {
    specialArgs = {
      inherit modpackModules;
    }
    // specialArgs;
    modules = [ baseModule ] ++ modules;
  }
)
