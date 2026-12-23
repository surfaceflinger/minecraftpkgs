{
  lib,
  callPackage,
  formats,
  jq,
  legacyPackages,
  loaderPackages,
  modpackModules,
  mkReproZip,
  runCommand,
  zip,
}:

let
  inherit (lib) optionalAttrs optionalString;
  json = formats.json { };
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

  mkPack =
    eval:
    let
      cfg = eval.config;
      loader = loaderIds.${cfg.loader};
      matchesLoader =
        cfg.loaderPackage != null && (cfg.loaderPackage.version or null) == cfg.loaderVersion;
      defaultLoader = loaderPackages.${loader.key} or null;
      knownLoader =
        if matchesLoader then
          cfg.loaderPackage
        else if (defaultLoader.version or null) == cfg.loaderVersion then
          defaultLoader
        else
          null;
      checkLoader =
        lib.assertMsg (cfg.loaderPackage != null)
          "modpack '${cfg.name}': .zip and .server require a loaderPackage; use .mrpack for an external loader"
        && lib.assertMsg matchesLoader "modpack '${cfg.name}': loaderVersion ${cfg.loaderVersion} does not match ${cfg.loaderPackage.name} (${
          cfg.loaderPackage.version or "unknown version"
        })";
      checkTarget =
        lib.assertMsg
          (
            cfg.loader != "neoforge"
            || knownLoader == null
            || (knownLoader.minecraftVersion or null) == cfg.minecraftVersion
          )
          "modpack '${cfg.name}': NeoForge ${cfg.loaderVersion} targets Minecraft ${
            knownLoader.minecraftVersion or "unknown"
          }, requested ${cfg.minecraftVersion}";

      select =
        side: extra:
        let
          base = lib.filterAttrs (_: pkg: builtins.elem side (pkg.meta.purpose or [ side ])) cfg.mods;
          selected = lib.filterAttrs (_: v: v != null) (base // extra);
          available =
            selected
            // optionalAttrs (
              cfg.globalDatapacks.enable
              && cfg.globalDatapacks.package != null
              && !(extra ? global-datapacks)
              && !(cfg.mods ? global-datapacks)
            ) { global-datapacks = cfg.globalDatapacks.package; };
          datapacks = builtins.attrValues (
            lib.filterAttrs (
              name: pkg:
              pkg != null
              && lib.all (mod: builtins.hasAttr mod available) (cfg.datapackRequirements.${name} or [ ])
            ) cfg.datapacks
          );
          mods = if datapacks == [ ] then selected else available;
        in
        {
          inherit mods datapacks;
          files = lib.filterAttrs (
            _: f:
            f.enable && (f.side == "both" || f.side == side) && (f.mod == null || builtins.hasAttr f.mod mods)
          ) cfg.files;
        };
      client = select "client" (
        optionalAttrs (cfg.configManager.enable && !(cfg.mods ? configmanager)) {
          configmanager =
            if cfg.configManager.package != null then
              cfg.configManager.package
            else
              throw "modpack '${cfg.name}': no configmanager package exists for ${cfg.minecraftVersion}/${cfg.loader}";
        }
        // cfg.clientMods
      );
      server = select "server" cfg.serverMods;
      mkManifest = assets.mkManifest cfg knownLoader;
      clientManifest = mkManifest "client" client;
      stageClientPayload = dest: ''
        cp -rL ${clientManifest.payload} "${dest}"
        chmod -R u+w "${dest}"
      '';
      index = json.generate "modrinth.index.json" (
        {
          formatVersion = 1;
          game = "minecraft";
          versionId = cfg.version;
          inherit (cfg) name;
          files = [ ];
          dependencies = {
            minecraft = cfg.minecraftVersion;
            ${loader.key} = cfg.loaderVersion;
          };
        }
        // optionalAttrs (cfg.notes != "") { summary = cfg.notes; }
      );
      mrpack =
        runCommand "${cfg.pname}-mrpack-${cfg.version}"
          {
            pname = "${cfg.pname}-mrpack";
            inherit (cfg) version;
            nativeBuildInputs = [
              jq
              zip
            ];
            meta.description = "${cfg.name} client .mrpack for Minecraft ${cfg.minecraftVersion}";
            passthru.manifest = clientManifest;
          }
          ''
            work=$(mktemp -d)
            ${optionalString (cfg.icon != null) ''cp ${lib.escapeShellArg "${cfg.icon}"} "$work/icon.png"''}
            ${stageClientPayload "$work/overrides"}
            install -m644 ${index} "$work/modrinth.index.json"
            ${optionalString cfg.autoVersion ''
              hash=$(cd "$work" && find . -type f -print0 | LC_ALL=C sort -z | xargs -0 sha256sum | sha256sum | cut -c1-8)
              jq --arg v "${cfg.version}+$hash" '.versionId = $v' ${index} > "$work/modrinth.index.json"
            ''}
            ${mkReproZip "$out/${cfg.pname}-${cfg.version}.mrpack"}
          '';
    in
    {
      inherit (eval) config options;
      mrpack =
        assert checkTarget;
        lib.warn (
          "modpack '${cfg.name}' (.mrpack): the launcher fetches ${cfg.loader} ${cfg.loaderVersion} outside Nix; minecraftpkgs does not build that loader from source"
          + optionalString (
            matchesLoader
            && builtins.elem cfg.loader [
              "fabric"
              "neoforge"
            ]
          ) "; use .zip to bundle the source-built loader"
        ) mrpack;
      zip =
        assert checkLoader;
        assert checkTarget;
        callPackage ./modpack/prism.nix {
          inherit cfg stageClientPayload;
          inherit (loader) uid;
          manifest = clientManifest;
        };
      server =
        assert checkLoader;
        assert checkTarget;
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
