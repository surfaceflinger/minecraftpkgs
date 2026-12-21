{
  lib,
  pkgs,
  jq,
  mk-servers-dat,
  python3,
  runCommand,
  unzip,
  zip,
  formats,
  legacyPackages,
  loaderPackages,
}:

let
  jsonFormat = formats.json { };
  tomlFormat = formats.toml { };
  propertiesFormat = formats.javaProperties { };

  loaderUids = {
    fabric = "net.fabricmc.fabric-loader";
    neoforge = "net.neoforged";
    quilt = "org.quiltmc.quilt-loader";
    forge = "net.minecraftforge";
    ornithe = "net.fabricmc.fabric-loader";
    ploceus = "net.fabricmc.fabric-loader";
  };

  mrpackLoaderKeys = {
    fabric = "fabric-loader";
    neoforge = "neoforge";
    quilt = "quilt-loader";
    forge = "forge";
    ornithe = "fabric-loader";
    ploceus = "fabric-loader";
  };

  defaultLoaderPackages = {
    fabric = loaderPackages.fabric-loader;
    inherit (loaderPackages) neoforge;
  };

  forgeWrapperLib = {
    name = "io.github.zekerzhayard:ForgeWrapper:prism-2026-08-01";
    downloads.artifact = {
      sha1 = "852b7e59748da1512d40e38407eadb1f0031a996";
      size = 29800;
      url = "https://files.prismlauncher.org/maven/io/github/zekerzhayard/ForgeWrapper/prism-2026-08-01/ForgeWrapper-prism-2026-08-01.jar";
    };
  };

  stringifyProp = v: if builtins.isBool v then lib.boolToString v else toString v;

  formatColonVal =
    v:
    if builtins.isBool v then
      lib.boolToString v
    else if builtins.isList v then
      builtins.toJSON v
    else
      toString v;

  renderFile =
    packName: relPath: f:
    let
      badPath = lib.hasPrefix "/" relPath || builtins.elem ".." (lib.splitString "/" relPath);
      sourcesSet = lib.count (x: x != null) [
        f.source
        f.text
        f.settings
      ];
      fileName = builtins.baseNameOf relPath;
      fmt =
        if f.format != null then
          f.format
        else if lib.hasSuffix ".json" relPath || lib.hasSuffix ".json5" relPath then
          "json"
        else if lib.hasSuffix ".toml" relPath then
          "toml"
        else if lib.hasSuffix ".properties" relPath then
          "properties"
        else if fileName == "options.txt" then
          "colon"
        else
          throw "modpack '${packName}': cannot infer format for files.\"${relPath}\"; set `format` explicitly";
    in
    assert lib.assertMsg (!badPath) "modpack '${packName}': invalid relative file path '${relPath}'";
    assert lib.assertMsg (sourcesSet == 1)
      "modpack '${packName}': files.\"${relPath}\" must set exactly one of `source`, `text`, or `settings`";
    if f.source != null then
      f.source
    else if f.text != null then
      pkgs.writeText fileName f.text
    else if fmt == "json" then
      jsonFormat.generate fileName f.settings
    else if fmt == "toml" then
      tomlFormat.generate fileName f.settings
    else if fmt == "properties" then
      propertiesFormat.generate fileName (lib.mapAttrs (_: stringifyProp) f.settings)
    else
      pkgs.writeText fileName (
        lib.concatStringsSep "\n" (lib.mapAttrsToList (k: v: "${k}:${formatColonVal v}") f.settings) + "\n"
      );

  pkgType = lib.mkOptionType {
    name = "nullable-package";
    description = "null or package (deduplicated when identical across modules)";
    check = v: v == null || lib.isDerivation v || builtins.isPath v;
    merge =
      loc: defs:
      let
        vals = map (d: d.value) defs;
        first = builtins.head vals;
        key =
          v:
          if v == null then
            null
          else if lib.isDerivation v then
            v.drvPath
          else
            toString v;
        firstKey = key first;
      in
      if builtins.all (v: key v == firstKey) vals then
        first
      else
        lib.mergeUniqueOption { message = "conflicting packages for `${lib.showOption loc}`"; } loc defs;
  };

  fileSubmodule = lib.types.submodule {
    options = {
      enable = lib.mkOption {
        type = lib.types.bool;
        default = true;
      };
      side = lib.mkOption {
        type = lib.types.enum [
          "client"
          "server"
          "both"
        ];
        default = "client";
      };
      managed = lib.mkOption {
        type = lib.types.bool;
        default = true;
      };
      source = lib.mkOption {
        type = lib.types.nullOr lib.types.path;
        default = null;
      };
      text = lib.mkOption {
        type = lib.types.nullOr lib.types.lines;
        default = null;
      };
      settings = lib.mkOption {
        type = lib.types.nullOr jsonFormat.type;
        default = null;
      };
      format = lib.mkOption {
        type = lib.types.nullOr (
          lib.types.enum [
            "json"
            "toml"
            "properties"
            "colon"
          ]
        );
        default = null;
      };
    };
  };

  serverSubmodule = lib.types.submodule {
    options = {
      name = lib.mkOption { type = lib.types.str; };
      ip = lib.mkOption { type = lib.types.str; };
      resourcePack = lib.mkOption {
        type = lib.types.enum [
          "prompt"
          "enabled"
          "disabled"
        ];
        default = "prompt";
      };
      hidden = lib.mkOption {
        type = lib.types.bool;
        default = false;
      };
      icon = lib.mkOption {
        type = lib.types.nullOr lib.types.path;
        default = null;
      };
      viaFabricPlus.forcedVersion = lib.mkOption {
        type = lib.types.nullOr lib.types.str;
        default = null;
      };
    };
  };

  mkServersDat =
    servers:
    let
      spec = jsonFormat.generate "servers.json" (
        map (s: {
          inherit (s)
            name
            ip
            resourcePack
            hidden
            ;
          iconPath = lib.optionalString (s.icon != null) "${s.icon}";
          viaFabricPlusForcedVersion = lib.optionalString (
            s.viaFabricPlus.forcedVersion != null
          ) s.viaFabricPlus.forcedVersion;
        }) servers
      );
    in
    runCommand "servers.dat" { } ''
      ${lib.getExe mk-servers-dat} ${spec} $out
    '';

  rpEntry = pkg: "file/${pkg.pname}-${pkg.version}.zip";

  baseModule =
    { config, ... }:
    let
      mcPkgs = legacyPackages.${config.minecraftVersion} or { };
      loaderMods = mcPkgs.${config.loader} or { };
      activeRps = builtins.attrValues (lib.filterAttrs (_: v: v != null) config.resourcepacks);
    in
    {
      config = {
        _module.args = {
          inherit pkgs;
          minecraftpkgs = legacyPackages;
          mods = loaderMods;
          resourcepacks = mcPkgs.resourcepacks or { };
          datapacks = mcPkgs.datapacks or { };
        };
        files = {
          "servers.dat" = lib.mkIf (config.servers != [ ]) {
            side = "client";
            managed = lib.mkDefault true;
            source = lib.mkDefault (mkServersDat config.servers);
          };
          "options.txt" = lib.mkIf (activeRps != [ ] || config.extraResourcePacks != [ ]) {
            settings.resourcePacks = lib.mkDefault (
              [ "vanilla" ] ++ map rpEntry activeRps ++ config.extraResourcePacks
            );
          };
          "config/iris.properties" = lib.mkIf (config.activeShaderpack != null) {
            settings.shaderPack = lib.mkDefault config.activeShaderpack;
          };
        };
      };

      options = {
        name = lib.mkOption { type = lib.types.str; };
        pname = lib.mkOption {
          type = lib.types.str;
          default = lib.strings.sanitizeDerivationName (
            lib.toLower (builtins.replaceStrings [ " " ] [ "-" ] config.name)
          );
        };
        version = lib.mkOption { type = lib.types.str; };
        autoVersion = lib.mkOption {
          type = lib.types.bool;
          default = true;
        };
        notes = lib.mkOption {
          type = lib.types.str;
          default = "";
        };
        icon = lib.mkOption {
          type = lib.types.nullOr lib.types.path;
          default = null;
        };
        minecraftVersion = lib.mkOption { type = lib.types.str; };
        loader = lib.mkOption { type = lib.types.enum (builtins.attrNames loaderUids); };
        loaderPackage = lib.mkOption {
          type = lib.types.nullOr lib.types.package;
          default = defaultLoaderPackages.${config.loader} or null;
        };
        loaderVersion = lib.mkOption {
          type = lib.types.str;
          default =
            if config.loaderPackage != null then
              config.loaderPackage.version
            else
              throw "modpack '${config.name}': no default loaderVersion for '${config.loader}'; set it explicitly";
        };
        configManager = {
          enable = lib.mkOption {
            type = lib.types.bool;
            default = true;
          };
          package = lib.mkOption {
            type = lib.types.nullOr lib.types.package;
            default = loaderMods.configmanager or null;
          };
        };
        verify = {
          enable = lib.mkOption {
            type = lib.types.bool;
            default = true;
          };
          ignoreMissing = lib.mkOption {
            type = lib.types.listOf lib.types.str;
            default = [ ];
          };
        };
        mods = lib.mkOption {
          type = lib.types.attrsOf pkgType;
          default = { };
        };
        clientMods = lib.mkOption {
          type = lib.types.attrsOf pkgType;
          default = { };
        };
        serverMods = lib.mkOption {
          type = lib.types.attrsOf pkgType;
          default = { };
        };
        resourcepacks = lib.mkOption {
          type = lib.types.attrsOf pkgType;
          default = { };
        };
        extraResourcePacks = lib.mkOption {
          type = lib.types.listOf lib.types.str;
          default = [ ];
        };
        shaderpacks = lib.mkOption {
          type = lib.types.attrsOf pkgType;
          default = { };
        };
        activeShaderpack = lib.mkOption {
          type = lib.types.nullOr lib.types.str;
          default = null;
        };
        datapacks = lib.mkOption {
          type = lib.types.attrsOf pkgType;
          default = { };
        };
        files = lib.mkOption {
          type = lib.types.attrsOf fileSubmodule;
          default = { };
        };
        servers = lib.mkOption {
          type = lib.types.listOf serverSubmodule;
          default = [ ];
        };
      };
    };

  installAssets =
    op: subDir: glob: dest: pkgsList:
    lib.concatMapStringsSep "\n" (pkg: ''
      if [ -d "${pkg}/${subDir}" ]; then
        for f in "${pkg}/${subDir}"/${glob}; do
          [ -e "$f" ] || continue
          target="${dest}/$(basename "$f")"
          [ ! -e "$target" ] || { echo "duplicate file: $target" >&2; exit 1; }
          ${op} "$f" "$target"
        done
      else
        target="${dest}/$(basename "${pkg}")"
        [ ! -e "$target" ] || { echo "duplicate file: $target" >&2; exit 1; }
        ${op} "${pkg}" "$target"
      fi
    '') pkgsList;

  mkReproZip = srcDir: outFile: ''
    cd "${srcDir}"
    find . -exec touch -d '@315532800' {} +
    mkdir -p "$(dirname "${outFile}")"
    TZ=UTC find . -type f | LC_ALL=C sort | sed 's|^\./||' | zip -q -X -@ "${outFile}"
  '';

  installLoaderPatch =
    cfg:
    if cfg.loaderPackage == null then
      ""
    else if cfg.loader == "fabric" then
      ''
        mkdir -p "$work/libraries" "$work/patches"
        loaderJar=$(echo "${cfg.loaderPackage}/share/java"/fabric-loader-*.jar)
        loaderFile="fabric-loader-${cfg.loaderVersion}.jar"
        cp "$loaderJar" "$work/libraries/$loaderFile"
        unzip -p "$loaderJar" fabric-installer.json | jq \
          --arg ver "${cfg.loaderVersion}" \
          --arg file "$loaderFile" \
          '{
            formatVersion: 1,
            name: "Fabric Loader",
            uid: "net.fabricmc.fabric-loader",
            version: $ver,
            order: 10,
            type: "release",
            mainClass: .mainClass.client,
            requires: [{ uid: "net.fabricmc.intermediary" }],
            conflicts: [
              { uid: "net.neoforged" },
              { uid: "net.minecraftforge" },
              { uid: "org.quiltmc.quilt-loader" },
              { uid: "com.mumfrey.liteloader" }
            ],
            libraries: (
              (.libraries.common | map({ name, url }))
              + [{
                "MMC-hint": "local",
                "MMC-filename": $file,
                name: ("net.fabricmc:fabric-loader:" + $ver)
              }]
            )
          }' > "$work/patches/net.fabricmc.fabric-loader.json"
      ''
    else if cfg.loader == "neoforge" then
      ''
        mkdir -p "$work/libraries" "$work/patches"
        installerJar=$(echo "${cfg.loaderPackage}/share/java"/neoforge-*-installer.jar)
        universalJar=$(echo "${cfg.loaderPackage}/share/java"/neoforge-*-universal.jar)
        installerFile="neoforge-${cfg.loaderVersion}-installer.jar"
        universalFile="neoforge-${cfg.loaderVersion}-universal.jar"
        cp "$installerJar" "$work/libraries/$installerFile"
        cp "$universalJar" "$work/libraries/$universalFile"
        jq -n \
          --arg mc "${cfg.minecraftVersion}" \
          --arg ver "${cfg.loaderVersion}" \
          --arg installerFile "$installerFile" \
          --arg universalFile "$universalFile" \
          --argjson wrapper '${builtins.toJSON forgeWrapperLib}' \
          --argjson vj "$(unzip -p "$installerJar" version.json)" \
          --argjson ip "$(unzip -p "$installerJar" install_profile.json)" \
          '{
            formatVersion: 1,
            name: "NeoForge",
            uid: "net.neoforged",
            version: $ver,
            order: 5,
            type: "release",
            mainClass: "io.github.zekerzhayard.forgewrapper.installer.Main",
            "+jvmArgs": [("-Dforgewrapper.installer=../libraries/" + $installerFile)],
            minecraftArguments: (
              "--username ''${auth_player_name} --version ''${version_name} --gameDir ''${game_directory} --assetsDir ''${assets_root} --assetIndex ''${assets_index_name} --uuid ''${auth_uuid} --accessToken ''${auth_access_token} --userType ''${user_type} --versionType ''${version_type} "
              + ($vj.arguments.game | join(" "))
            ),
            requires: [{ uid: "net.minecraft", equals: $mc }],
            conflicts: [
              { uid: "net.minecraftforge" },
              { uid: "net.fabricmc.fabric-loader" },
              { uid: "org.quiltmc.quilt-loader" },
              { uid: "com.mumfrey.liteloader" }
            ],
            libraries: ([$wrapper] + $vj.libraries),
            mavenFiles: (
              [{
                "MMC-hint": "local",
                "MMC-filename": $installerFile,
                name: ("net.neoforged:neoforge:" + $ver + ":installer")
              }]
              + ($ip.libraries | map(
                if .name == ("net.neoforged:neoforge:" + $ver + ":universal") then
                  {
                    "MMC-hint": "local",
                    "MMC-filename": $universalFile,
                    name: .name
                  }
                else . end
              ))
            )
          }' > "$work/patches/net.neoforged.json"
      ''
    else
      "";

  mkPack =
    eval:
    let
      cfg = eval.config;

      hasPurpose =
        side: pkg:
        builtins.elem side (
          pkg.meta.purpose or [
            "client"
            "server"
          ]
        );
      nonNull = lib.filterAttrs (_: v: v != null);

      clientModList = builtins.attrValues (
        nonNull (
          lib.filterAttrs (_: v: v != null && hasPurpose "client" v) cfg.mods
          // lib.optionalAttrs cfg.configManager.enable {
            configmanager =
              if cfg.configManager.package != null then
                cfg.configManager.package
              else
                throw "modpack '${cfg.name}': configManager.enable is true, but no configmanager package exists for ${cfg.minecraftVersion}/${cfg.loader}";
          }
          // cfg.clientMods
        )
      );

      serverModList = builtins.attrValues (
        nonNull (lib.filterAttrs (_: v: v != null && hasPurpose "server" v) cfg.mods // cfg.serverMods)
      );

      resourcepackList = builtins.attrValues (nonNull cfg.resourcepacks);
      shaderpackList = builtins.attrValues (nonNull cfg.shaderpacks);
      datapackList = builtins.attrValues (nonNull cfg.datapacks);

      enabledFiles = lib.filterAttrs (_: f: f.enable) cfg.files;
      clientFiles = lib.filterAttrs (_: f: f.side == "client" || f.side == "both") enabledFiles;
      serverFiles = lib.filterAttrs (_: f: f.side == "server" || f.side == "both") enabledFiles;

      verifyCmd =
        side: modsDir: manifestOut:
        let
          ignoreArgs = lib.concatMapStringsSep " " (
            m: "--ignore-missing ${lib.escapeShellArg m}"
          ) cfg.verify.ignoreMissing;
          loaderJarArg = lib.optionalString (cfg.loader == "fabric" && cfg.loaderPackage != null) ''
            --loader-jar "$(echo "${cfg.loaderPackage}/share/java"/fabric-loader-*.jar)" \
          '';
        in
        ''
          ${python3}/bin/python3 ${./verify-modpack.py} \
            --mods-dir "${modsDir}" \
            --loader ${lib.escapeShellArg cfg.loader} \
            --loader-version ${lib.escapeShellArg cfg.loaderVersion} \
            ${loaderJarArg} \
            --mc-version ${lib.escapeShellArg cfg.minecraftVersion} \
            --side ${side} \
            --name ${lib.escapeShellArg cfg.name} \
            --version ${lib.escapeShellArg cfg.version} \
            ${ignoreArgs} \
            ${lib.optionalString (!cfg.verify.enable) "--no-verify"} \
            ${lib.optionalString (manifestOut != "") ''--manifest-out "${manifestOut}"''}
        '';

      mkManifest =
        side: modList:
        runCommand "${cfg.pname}-${side}-manifest-${cfg.version}.json" { } ''
          mods=$(mktemp -d)
          ${installAssets "ln -s" "share/java" "*.jar" "$mods" modList}
          ${verifyCmd side "$mods" "$out"}
        '';

      clientManifest = mkManifest "client" clientModList;
      serverManifest = mkManifest "server" serverModList;

      instanceCfg = pkgs.writeText "instance.cfg" (
        lib.concatStringsSep "\n" (
          [
            "InstanceType=OneSix"
            "name=${cfg.name}"
          ]
          ++ lib.optional (cfg.icon != null) "iconKey=pack"
          ++ lib.optional (cfg.notes != "") "notes=${builtins.replaceStrings [ "\n" ] [ "\\n" ] cfg.notes}"
        )
        + "\n"
      );

      mmcPack = jsonFormat.generate "mmc-pack.json" {
        formatVersion = 1;
        components = [
          {
            important = true;
            uid = "net.minecraft";
            version = cfg.minecraftVersion;
          }
          {
            uid = loaderUids.${cfg.loader};
            version = cfg.loaderVersion;
          }
        ];
      };

      mrpackIndexBase = jsonFormat.generate "modrinth.index.json" (
        {
          formatVersion = 1;
          game = "minecraft";
          versionId = cfg.version;
          inherit (cfg) name;
          files = [ ];
          dependencies = {
            minecraft = cfg.minecraftVersion;
            ${mrpackLoaderKeys.${cfg.loader}} = cfg.loaderVersion;
          };
        }
        // lib.optionalAttrs (cfg.notes != "") { summary = cfg.notes; }
      );

      stageClientPayload =
        dest:
        ''
          mkdir -p "${dest}/mods"
          ${installAssets "cp" "share/java" "*.jar" "${dest}/mods" clientModList}
          ${lib.optionalString (resourcepackList != [ ]) ''
            mkdir -p "${dest}/resourcepacks"
            ${installAssets "cp" "share/minecraft/resourcepacks" "*.zip" "${dest}/resourcepacks"
              resourcepackList
            }
          ''}
          ${lib.optionalString (shaderpackList != [ ]) ''
            mkdir -p "${dest}/shaderpacks"
            ${installAssets "cp" "share/minecraft/shaderpacks" "*.zip" "${dest}/shaderpacks" shaderpackList}
          ''}
        ''
        + lib.concatStringsSep "\n" (
          lib.mapAttrsToList (
            relPath: f:
            let
              target =
                if cfg.configManager.enable && f.managed then
                  "${dest}/config/modpack_defaults/${relPath}"
                else
                  "${dest}/${relPath}";
            in
            ''
              install -Dm644 ${renderFile cfg.name relPath f} "${target}"
            ''
          ) clientFiles
        );

      renderedServerFiles = lib.mapAttrs (relPath: f: renderFile cfg.name relPath f) serverFiles;

      installServerFiles = lib.concatStringsSep "\n" (
        lib.mapAttrsToList (relPath: drv: ''
          mkdir -p "$out/$(dirname ${lib.escapeShellArg relPath})"
          ln -s ${drv} "$out/${relPath}"
        '') renderedServerFiles
      );

      clientMrpack =
        runCommand "${cfg.pname}-client-${cfg.version}"
          {
            pname = "${cfg.pname}-client";
            inherit (cfg) version;
            nativeBuildInputs = [
              jq
              zip
            ];
            meta.description = "${cfg.name} client .mrpack for Minecraft ${cfg.minecraftVersion}";
            passthru = {
              prism = clientPrism;
              manifest = clientManifest;
            };
          }
          ''
            # Force build-time verification before packing.
            test -s ${clientManifest}
            work=$(mktemp -d)
            ${lib.optionalString (cfg.icon != null) ''
              cp ${cfg.icon} "$work/icon.png"
            ''}
            ${stageClientPayload "$work/overrides"}
            ${
              if cfg.autoVersion then
                ''
                  hash=$(cd "$work/overrides" && LC_ALL=C find . -type f | LC_ALL=C sort | xargs sha256sum | sha256sum | cut -c1-8)
                  jq --arg v "${cfg.version}+$hash" '.versionId = $v' ${mrpackIndexBase} > "$work/modrinth.index.json"
                ''
              else
                ''
                  cp ${mrpackIndexBase} "$work/modrinth.index.json"
                ''
            }
            ${mkReproZip "$work" "$out/${cfg.pname}-${cfg.version}.mrpack"}
          '';

      clientPrism =
        runCommand "${cfg.pname}-prism-${cfg.version}"
          {
            pname = "${cfg.pname}-prism";
            inherit (cfg) version;
            nativeBuildInputs = [
              jq
              unzip
              zip
            ];
            meta.description = "${cfg.name} client Prism/MultiMC instance for Minecraft ${cfg.minecraftVersion}";
            passthru.manifest = clientManifest;
          }
          ''
            test -s ${clientManifest}
            work=$(mktemp -d)
            cp ${instanceCfg} "$work/instance.cfg"
            cp ${mmcPack} "$work/mmc-pack.json"
            ${lib.optionalString (cfg.icon != null) ''
              cp ${cfg.icon} "$work/pack.${lib.last (lib.splitString "." (baseNameOf (toString cfg.icon)))}"
            ''}
            ${installLoaderPatch cfg}
            ${stageClientPayload "$work/minecraft"}
            ${mkReproZip "$work" "$out/${cfg.pname}-${cfg.version}.zip"}
          '';

      serverSymlinks = {
        mods = "${serverDir}/mods";
      }
      // lib.optionalAttrs (datapackList != [ ]) { "world/datapacks" = "${serverDir}/datapacks"; }
      // renderedServerFiles;

      serverDir =
        runCommand "${cfg.pname}-server-${cfg.version}"
          {
            pname = "${cfg.pname}-server";
            inherit (cfg) version;
            meta.description = "${cfg.name} server pack for Minecraft ${cfg.minecraftVersion}";
            passthru = {
              zip = serverZip;
              loader = cfg.loaderPackage;
              manifest = serverManifest;
              symlinks = serverSymlinks;
            };
          }
          ''
            test -s ${serverManifest}
            mkdir -p "$out/mods"
            ${installAssets "ln -s" "share/java" "*.jar" "$out/mods" serverModList}
            ${lib.optionalString (datapackList != [ ]) ''
              mkdir -p "$out/datapacks"
              ${installAssets "ln -s" "share/minecraft/datapacks" "*.zip" "$out/datapacks" datapackList}
            ''}
            ${lib.optionalString (cfg.loaderPackage != null) ''
              mkdir -p "$out/loader"
              ${installAssets "ln -s" "share/java" "*.jar" "$out/loader" [ cfg.loaderPackage ]}
            ''}
            ${installServerFiles}
          '';

      serverZip =
        runCommand "${cfg.pname}-server-zip-${cfg.version}"
          {
            pname = "${cfg.pname}-server-zip";
            inherit (cfg) version;
            nativeBuildInputs = [ zip ];
            meta.description = "${cfg.name} server archive for Minecraft ${cfg.minecraftVersion}";
          }
          ''
            work=$(mktemp -d)
            cp -rL "${serverDir}/." "$work/"
            chmod -R u+w "$work"
            ${mkReproZip "$work" "$out/${cfg.pname}-server-${cfg.version}.zip"}
          '';
    in
    {
      inherit (eval) config options;
      client = clientMrpack;
      server = serverDir;
      extendModules = args: mkPack (eval.extendModules args);
    };
in
{
  modules,
  specialArgs ? { },
}:
mkPack (
  lib.evalModules {
    inherit specialArgs;
    modules = [ baseModule ] ++ modules;
  }
)
