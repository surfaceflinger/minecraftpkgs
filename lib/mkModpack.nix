{
  lib,
  pkgs,
  global-datapacks,
  jdk25,
  jq,
  mk-servers-dat,
  mojang,
  python3,
  runCommand,
  unzip,
  zip,
  formats,
  fetchurl,
  legacyPackages,
  loaderPackages,
}:

let
  inherit (lib) mkOption optionalAttrs optionalString;
  inherit (lib.types)
    bool
    enum
    int
    lines
    listOf
    nullOr
    path
    package
    str
    ;

  jsonFormat = formats.json { };
  tomlFormat = formats.toml { };
  propertiesFormat = formats.javaProperties { };

  req = type: mkOption { inherit type; };
  opt = type: default: mkOption { inherit type default; };
  attrsOpt = names: lib.genAttrs names (_: opt (lib.types.attrsOf pkgType) { });
  listOpt = names: lib.genAttrs names (_: opt (listOf str) [ ]);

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
    ornithe = {
      uid = "net.fabricmc.fabric-loader";
      key = "fabric-loader";
    };
    ploceus = {
      uid = "net.fabricmc.fabric-loader";
      key = "fabric-loader";
    };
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
        else if fileName == "fabric_loader_dependencies.json" then
          "fabric-deps"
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
      strVal = v: if builtins.isBool v then lib.boolToString v else toString v;
    in
    assert lib.assertMsg (!badPath) "modpack '${packName}': invalid relative file path '${relPath}'";
    assert lib.assertMsg (sourcesSet == 1)
      "modpack '${packName}': files.\"${relPath}\" must set exactly one of `source`, `text`, or `settings`";
    if f.source != null then
      f.source
    else if f.text != null then
      pkgs.writeText fileName f.text
    else if fmt == "fabric-deps" then
      # Fabric Loader's streaming parser requires `"version"` as the first JSON key.
      pkgs.writeText fileName ''
        {
          "version": ${toString (f.settings.version or 1)},
          "overrides": ${builtins.toJSON (f.settings.overrides or { })}
        }
      ''
    else if fmt == "json" then
      jsonFormat.generate fileName f.settings
    else if fmt == "toml" then
      tomlFormat.generate fileName f.settings
    else if fmt == "properties" then
      propertiesFormat.generate fileName (lib.mapAttrs (_: strVal) f.settings)
    else
      pkgs.writeText fileName (
        lib.concatStringsSep "\n" (
          lib.mapAttrsToList (
            k: v: "${k}:${if builtins.isList v then builtins.toJSON v else strVal v}"
          ) f.settings
        )
        + "\n"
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
      enable = opt bool true;
      mod = opt (nullOr str) null;
      side = opt (enum [
        "client"
        "server"
        "both"
      ]) "client";
      managed = opt bool true;
      source = opt (nullOr path) null;
      text = opt (nullOr lines) null;
      settings = opt (nullOr jsonFormat.type) null;
      format = opt (nullOr (enum [
        "json"
        "fabric-deps"
        "toml"
        "properties"
        "colon"
      ])) null;
    };
  };

  serverSubmodule = lib.types.submodule {
    options = {
      name = req str;
      ip = req str;
      resourcePack = opt (enum [
        "prompt"
        "enabled"
        "disabled"
      ]) "prompt";
      hidden = opt bool false;
      icon = opt (nullOr path) null;
      viaFabricPlus.forcedVersion = opt (nullOr str) null;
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
          iconPath = optionalString (s.icon != null) "${s.icon}";
          viaFabricPlusForcedVersion = optionalString (
            s.viaFabricPlus.forcedVersion != null
          ) s.viaFabricPlus.forcedVersion;
        }) servers
      );
    in
    runCommand "servers.dat" { } "${lib.getExe mk-servers-dat} ${spec} $out";

  baseModule =
    { config, ... }:
    let
      mcPkgs = legacyPackages.${config.minecraftVersion} or { };
      loaderMods = mcPkgs.${config.loader} or { };
      activeRps = builtins.attrValues (lib.filterAttrs (_: v: v != null) config.resourcepacks);
      rpEntry = pkg: "file/${pkg.pname}-${pkg.version}.zip";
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
        name = req str;
        pname = mkOption {
          type = str;
          default = lib.strings.sanitizeDerivationName (
            lib.toLower (builtins.replaceStrings [ " " ] [ "-" ] config.name)
          );
        };
        version = req str;
        autoVersion = opt bool true;
        notes = opt str "";
        icon = opt (nullOr path) null;
        minecraftVersion = req str;
        loader = req (enum (builtins.attrNames loaderIds));
        loaderPackage = mkOption {
          type = nullOr package;
          default = defaultLoaderPackages.${config.loader} or null;
        };
        loaderVersion = mkOption {
          type = str;
          default =
            if config.loaderPackage != null then
              config.loaderPackage.version
            else
              throw "modpack '${config.name}': no default loaderVersion for '${config.loader}'; set it explicitly";
        };
        configManager = {
          enable = opt bool true;
          package = mkOption {
            type = nullOr package;
            default = loaderMods.configmanager or null;
          };
        };
        globalDatapacks = {
          enable = opt bool true;
          package = opt (nullOr package) global-datapacks;
        };
        verify = {
          enable = opt bool true;
          ignoreMissing = opt (listOf str) [ ];
        };
        prism = {
          minMemory = opt (nullOr int) null;
          maxMemory = opt (nullOr int) null;
          jvmArgs = opt (listOf str) [ ];
          wrapperCommand = opt (nullOr str) null;
          enableGamemode = opt (nullOr bool) null;
          useDiscreteGpu = opt (nullOr bool) null;
        };
        activeShaderpack = opt (nullOr str) null;
        files = opt (lib.types.attrsOf fileSubmodule) { };
        servers = opt (listOf serverSubmodule) [ ];
      }
      // attrsOpt [
        "mods"
        "clientMods"
        "serverMods"
        "resourcepacks"
        "shaderpacks"
        "datapacks"
      ]
      // listOpt [ "extraResourcePacks" ];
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

  conflictsJson =
    selfUid:
    builtins.toJSON (
      map (u: { uid = u; }) (
        builtins.filter (u: u != selfUid) [
          "net.neoforged"
          "net.minecraftforge"
          "net.fabricmc.fabric-loader"
          "org.quiltmc.quilt-loader"
          "com.mumfrey.liteloader"
        ]
      )
    );

  installLoaderPatch =
    cfg:
    if cfg.loaderPackage == null then
      ""
    else
      let
        commonHeader = ''
          mkdir -p "$work/libraries" "$work/patches"
        '';
      in
      commonHeader
      + (
        if cfg.loader == "fabric" then
          ''
            loaderJar=$(echo "${cfg.loaderPackage}/share/java"/fabric-loader-*.jar)
            loaderFile="fabric-loader-${cfg.loaderVersion}.jar"
            cp "$loaderJar" "$work/libraries/$loaderFile"
            unzip -p "$loaderJar" fabric-installer.json | jq \
              --arg ver "${cfg.loaderVersion}" \
              --arg file "$loaderFile" \
              --argjson conflicts '${conflictsJson "net.fabricmc.fabric-loader"}' \
              '{
                formatVersion: 1, name: "Fabric Loader", uid: "net.fabricmc.fabric-loader",
                version: $ver, order: 10, type: "release", mainClass: .mainClass.client,
                requires: [{ uid: "net.fabricmc.intermediary" }], conflicts: $conflicts,
                libraries: (
                  (.libraries.common | map({ name, url }))
                  + [{ "MMC-hint": "local", "MMC-filename": $file, name: ("net.fabricmc:fabric-loader:" + $ver) }]
                )
              }' > "$work/patches/net.fabricmc.fabric-loader.json"
          ''
        else if cfg.loader == "neoforge" then
          ''
            installerJar=$(echo "${cfg.loaderPackage}/share/java"/neoforge-*-installer.jar)
            universalJar=$(echo "${cfg.loaderPackage}/share/java"/neoforge-*-universal.jar)
            installerFile="neoforge-${cfg.loaderVersion}-installer.jar"
            universalFile="neoforge-${cfg.loaderVersion}-universal.jar"
            cp "$installerJar" "$work/libraries/$installerFile"
            cp "$universalJar" "$work/libraries/$universalFile"
            jq -n \
              --arg mc "${cfg.minecraftVersion}" --arg ver "${cfg.loaderVersion}" \
              --arg installerFile "$installerFile" --arg universalFile "$universalFile" \
              --argjson wrapper '${builtins.toJSON forgeWrapperLib}' \
              --argjson conflicts '${conflictsJson "net.neoforged"}' \
              --argjson vj "$(unzip -p "$installerJar" version.json)" \
              --argjson ip "$(unzip -p "$installerJar" install_profile.json)" \
              '{
                formatVersion: 1, name: "NeoForge", uid: "net.neoforged",
                version: $ver, order: 5, type: "release",
                mainClass: "io.github.zekerzhayard.forgewrapper.installer.Main",
                "+jvmArgs": [("-Dforgewrapper.installer=../libraries/" + $installerFile)],
                minecraftArguments: (
                  "--username ''${auth_player_name} --version ''${version_name} --gameDir ''${game_directory} --assetsDir ''${assets_root} --assetIndex ''${assets_index_name} --uuid ''${auth_uuid} --accessToken ''${auth_access_token} --userType ''${user_type} --versionType ''${version_type} "
                  + ($vj.arguments.game | join(" "))
                ),
                requires: [{ uid: "net.minecraft", equals: $mc }], conflicts: $conflicts,
                libraries: ([$wrapper] + $vj.libraries),
                mavenFiles: (
                  [{ "MMC-hint": "local", "MMC-filename": $installerFile, name: ("net.neoforged:neoforge:" + $ver + ":installer") }]
                  + ($ip.libraries | map(
                    if .name == ("net.neoforged:neoforge:" + $ver + ":universal")
                    then { "MMC-hint": "local", "MMC-filename": $universalFile, name: .name }
                    else . end
                  ))
                )
              }' > "$work/patches/net.neoforged.json"
          ''
        else
          ""
      );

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
      values = attrs: builtins.attrValues (nonNull attrs);

      resourcepackList = values cfg.resourcepacks;
      shaderpackList = values cfg.shaderpacks;
      datapackList = values cfg.datapacks;

      needGlobalDatapacks =
        cfg.globalDatapacks.enable && datapackList != [ ] && cfg.globalDatapacks.package != null;

      mkModList =
        side: extra:
        values (
          lib.filterAttrs (_: v: hasPurpose side v) cfg.mods
          // lib.optionalAttrs needGlobalDatapacks { global-datapacks = cfg.globalDatapacks.package; }
          // extra
        );

      clientModList = mkModList "client" (
        lib.optionalAttrs cfg.configManager.enable {
          configmanager =
            if cfg.configManager.package != null then
              cfg.configManager.package
            else
              throw "modpack '${cfg.name}': configManager.enable is true, but no configmanager package exists for ${cfg.minecraftVersion}/${cfg.loader}";
        }
        // cfg.clientMods
      );
      serverModList = mkModList "server" cfg.serverMods;

      enabledFiles = lib.filterAttrs (
        _: f: f.enable && (f.mod == null || cfg.mods.${f.mod} != null)
      ) cfg.files;
      clientFiles = lib.filterAttrs (_: f: f.side != "server") enabledFiles;
      serverFiles = lib.filterAttrs (_: f: f.side != "client") enabledFiles;

      mkManifest =
        side: modList:
        let
          spec = jsonFormat.generate "${cfg.pname}-${side}-verify.json" {
            inherit (cfg)
              name
              version
              minecraftVersion
              loader
              loaderVersion
              ;
            inherit side;
            loaderDir = optionalString (
              cfg.loader == "fabric" && cfg.loaderPackage != null
            ) "${cfg.loaderPackage}/share/java";
            inherit (cfg.verify) ignoreMissing;
            noVerify = !cfg.verify.enable;
            packages = map (
              pkg:
              let
                lics = lib.toList (pkg.meta.license or [ ]);
                names = map (l: l.spdxId or l.shortName or l.fullName or "unknown") lics;
              in
              {
                dir = "${pkg}";
                license = if names == [ ] then "unknown" else lib.concatStringsSep " & " names;
                free = lib.all (l: l.free or true) lics;
              }
            ) modList;
          };
        in
        runCommand "${cfg.pname}-${side}-manifest-${cfg.version}.json" { } ''
          ${python3}/bin/python3 ${./verify-modpack.py} --spec ${spec} --manifest-out "$out"
        '';

      clientManifest = mkManifest "client" clientModList;
      serverManifest = mkManifest "server" serverModList;

      instanceCfg = pkgs.writeText "instance.cfg" (
        lib.concatStringsSep "\n" (
          let
            p = cfg.prism;
          in
          [
            "InstanceType=OneSix"
            "name=${cfg.name}"
          ]
          ++ lib.optional (cfg.icon != null) "iconKey=pack"
          ++ lib.optional (cfg.notes != "") "notes=${builtins.replaceStrings [ "\n" ] [ "\\n" ] cfg.notes}"
          ++ lib.optionals (p.minMemory != null || p.maxMemory != null) (
            [ "OverrideMemory=true" ]
            ++ lib.optional (p.minMemory != null) "MinMemAlloc=${toString p.minMemory}"
            ++ lib.optional (p.maxMemory != null) "MaxMemAlloc=${toString p.maxMemory}"
          )
          ++ lib.optionals (p.jvmArgs != [ ]) [
            "OverrideJavaArgs=true"
            ''JvmArgs="${lib.concatStringsSep " " p.jvmArgs}"''
          ]
          ++ lib.optionals (p.wrapperCommand != null) [
            "OverrideCommands=true"
            "WrapperCommand=${p.wrapperCommand}"
          ]
          ++ lib.optionals (p.enableGamemode != null || p.useDiscreteGpu != null) (
            [ "OverridePerformance=true" ]
            ++ lib.optional (
              p.enableGamemode != null
            ) "EnableFeralGamemode=${lib.boolToString p.enableGamemode}"
            ++ lib.optional (p.useDiscreteGpu != null) "UseDiscreteGpu=${lib.boolToString p.useDiscreteGpu}"
          )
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
            uid = loaderIds.${cfg.loader}.uid;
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
            ${loaderIds.${cfg.loader}.key} = cfg.loaderVersion;
          };
        }
        // optionalAttrs (cfg.notes != "") { summary = cfg.notes; }
      );

      assetStageLines =
        dest:
        lib.concatMapStringsSep "\n"
          (
            {
              sub,
              dir,
              list,
            }:
            optionalString (list != [ ]) ''
              mkdir -p "${dest}/${sub}"
              ${installAssets "cp" dir "*.zip" "${dest}/${sub}" list}
            ''
          )
          [
            {
              sub = "resourcepacks";
              dir = "share/minecraft/resourcepacks";
              list = resourcepackList;
            }
            {
              sub = "shaderpacks";
              dir = "share/minecraft/shaderpacks";
              list = shaderpackList;
            }
            {
              sub = "datapacks";
              dir = "share/minecraft/datapacks";
              list = datapackList;
            }
          ];

      stageClientPayload =
        dest:
        ''
          mkdir -p "${dest}/mods"
          ${installAssets "cp" "share/java" "*.jar" "${dest}/mods" clientModList}
          ${assetStageLines dest}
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
            "install -Dm644 ${renderFile cfg.name relPath f} \"${target}\""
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
        lib.warn
          "modpack '${cfg.name}' (.mrpack): the ${cfg.loader} ${cfg.loaderVersion} loader is fetched outside of Nix and is NOT source-built by minecraftpkgs; use .zip for the archive that bundles our source-built loader jars"
          (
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
                test -s ${clientManifest}
                work=$(mktemp -d)
                ${optionalString (cfg.icon != null) ''cp ${cfg.icon} "$work/icon.png"''}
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
              ''
          );

      clientZip =
        runCommand "${cfg.pname}-zip-${cfg.version}"
          {
            pname = "${cfg.pname}-zip";
            inherit (cfg) version;
            nativeBuildInputs = [
              jq
              unzip
              zip
            ];
            meta.description = "${cfg.name} client MultiMC/Prism .zip for Minecraft ${cfg.minecraftVersion}";
            passthru.manifest = clientManifest;
          }
          ''
            test -s ${clientManifest}
            work=$(mktemp -d)
            cp ${instanceCfg} "$work/instance.cfg"
            cp ${mmcPack} "$work/mmc-pack.json"
            ${optionalString (cfg.icon != null) ''
              cp ${cfg.icon} "$work/pack.${lib.last (lib.splitString "." (baseNameOf (toString cfg.icon)))}"
            ''}
            ${installLoaderPatch cfg}
            ${stageClientPayload "$work/minecraft"}
            ${mkReproZip "$work" "$out/${cfg.pname}-${cfg.version}.zip"}
          '';

      serverSymlinks = {
        mods = "${serverDir}/mods";
      }
      // optionalAttrs (datapackList != [ ]) { datapacks = "${serverDir}/datapacks"; }
      // renderedServerFiles;

      mcServerJar = (mojang.getVersion cfg.minecraftVersion).serverJar;

      mcServerUnpacked =
        runCommand "minecraft-server-unpacked-${cfg.minecraftVersion}" { nativeBuildInputs = [ unzip ]; }
          ''
            work=$(mktemp -d)
            unzip -q ${mcServerJar} -d "$work"
            mkdir -p "$out/libs"
            cp "$work/META-INF/versions/${cfg.minecraftVersion}/server-${cfg.minecraftVersion}.jar" "$out/server.jar"
            find "$work/META-INF/libraries" -name '*.jar' -exec cp {} "$out/libs/" \;
          '';

      canRunFabricServer =
        cfg.loader == "fabric" && cfg.loaderPackage != null && cfg.loaderPackage ? runtimeLibs;
      canRunNeoforgeServer = cfg.loader == "neoforge" && cfg.loaderPackage != null;

      neoforgeServerRuntime =
        let
          vj = lib.importJSON "${cfg.loaderPackage}/share/java/version.json";
          libInstalls = lib.concatMapStringsSep "\n" (
            l:
            let
              art = l.downloads.artifact;
            in
            "install -Dm644 ${fetchurl { inherit (art) url sha1; }} \"$out/libraries/${art.path}\""
          ) vj.libraries;
        in
        optionalString canRunNeoforgeServer (
          runCommand "neoforge-server-runtime-${cfg.loaderVersion}"
            {
              nativeBuildInputs = [
                jdk25
                unzip
              ];
            }
            ''
              installer=$(echo "${cfg.loaderPackage}/share/java"/*-installer.jar)
              universal=$(echo "${cfg.loaderPackage}/share/java"/*-universal.jar)
              mkdir -p "$out/libraries/net/neoforged/neoforge/${cfg.loaderVersion}"
              cp "$universal" "$out/libraries/net/neoforged/neoforge/${cfg.loaderVersion}/"
              ${libInstalls}
              unzip -p "$installer" data/client.lzma > client.lzma
              unzip -p "$installer" data/unix_args.txt > unix_args.txt
              java -cp "${cfg.loaderPackage.installertoolsJar}" net.neoforged.installertools.ConsoleTool \
                --task PROCESS_MINECRAFT_JAR \
                --no-mod-manifest \
                --input "${mcServerJar}" \
                --output "$out/libraries/net/neoforged/minecraft-server-patched/${cfg.loaderVersion}/minecraft-server-patched-${cfg.loaderVersion}.jar" \
                --extract-libraries-to "$out/libraries/" \
                --apply-patches "$PWD/client.lzma"
              sed -e "s|-DlibraryDirectory=libraries|-DlibraryDirectory=$out/libraries|g" \
                  -e "s|libraries/|$out/libraries/|g" \
                  unix_args.txt > "$out/args.txt"
            ''
        );

      launchCmd =
        if canRunFabricServer then
          ''
            # shellcheck disable=SC2086
            exec ${jdk25}/bin/java ''${JAVA_OPTS:-} \
              -Dfabric.gameJarPath="${mcServerUnpacked}/server.jar" \
              -cp "${cfg.loaderPackage}/share/java/*:${cfg.loaderPackage.runtimeLibs}/*:${mcServerUnpacked}/libs/*:${mcServerUnpacked}/server.jar" \
              net.fabricmc.loader.impl.launch.knot.KnotServer --nogui "$@"
          ''
        else if canRunNeoforgeServer then
          ''
            # shellcheck disable=SC2086
            exec ${jdk25}/bin/java ''${JAVA_OPTS:-} @${neoforgeServerRuntime}/args.txt --nogui "$@"
          ''
        else
          throw "modpack '${cfg.name}': server.run is supported for fabric and neoforge";

      serverRun = pkgs.writeShellApplication {
        name = "run-${cfg.pname}-server";
        text = ''
          dir="''${1:-./server-data}"
          if [ $# -gt 0 ]; then shift; fi
          mkdir -p "$dir"
          cd "$dir"
          ln -sfn "${serverDir}/mods" mods
          if [ -d "${serverDir}/datapacks" ]; then
            ln -sfn "${serverDir}/datapacks" datapacks
          fi
          if [ -d "${serverDir}/config" ]; then
            (cd "${serverDir}" && find config -type f) | while IFS= read -r rel; do
              mkdir -p "$(dirname "$rel")"
              ln -sfn "${serverDir}/$rel" "$rel"
            done
          fi
          ${launchCmd}
        '';
      };

      serverSmokeTest =
        let
          dpFlags = lib.concatMapStringsSep " " (
            dp: "--expect-datapack ${lib.escapeShellArg "${dp.pname}-${dp.version}.zip"}"
          ) datapackList;
        in
        runCommand "${cfg.pname}-smoke-test-${cfg.version}" { } ''
          mkdir -p "$out"
          ${python3}/bin/python3 ${./smoke-test.py} \
            --runner ${lib.getExe serverRun} \
            --workdir "$(mktemp -d)" \
            --log-out "$out/smoke.log" \
            ${dpFlags}
        '';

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
            }
            // optionalAttrs (canRunFabricServer || canRunNeoforgeServer) {
              run = serverRun;
              smokeTest = serverSmokeTest;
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
      mrpack = clientMrpack;
      zip = clientZip;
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
