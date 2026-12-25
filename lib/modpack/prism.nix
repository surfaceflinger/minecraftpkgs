{
  lib,
  formats,
  jq,
  loaderPackages,
  mkReproZip,
  runCommand,
  unzip,
  writeText,
  zip,
  cfg,
  uid,
  manifest,
  stageClientPayload,
}:

let
  inherit (cfg) loaderPackage loaderVersion;
  p = cfg.prism;
  # Prism unescapes the INI value before splitting the command line.
  jvmArgs = lib.concatMapStringsSep " " (arg: "'${lib.escape [ "\\" "'" ] arg}'") p.jvmArgs;
  instanceCfg = writeText "instance.cfg" (
    lib.concatStringsSep "\n" (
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
        "JvmArgs=${lib.escape [ "\\" "#" ] jvmArgs}"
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

  mmcPack = (formats.json { }).generate "mmc-pack.json" {
    formatVersion = 1;
    components = [
      {
        important = true;
        uid = "net.minecraft";
        version = cfg.minecraftVersion;
      }
      {
        inherit uid;
        version = loaderVersion;
      }
    ];
  };

  forgeWrapperLib = {
    name = "io.github.zekerzhayard:ForgeWrapper:prism-2026-08-01";
    downloads.artifact = {
      sha1 = "852b7e59748da1512d40e38407eadb1f0031a996";
      size = 29800;
      url = "https://files.prismlauncher.org/maven/io/github/zekerzhayard/ForgeWrapper/prism-2026-08-01/ForgeWrapper-prism-2026-08-01.jar";
    };
  };
  conflicts = builtins.toJSON (
    map (u: { uid = u; }) (
      lib.remove uid [
        "net.neoforged"
        "net.minecraftforge"
        "net.fabricmc.fabric-loader"
        "org.quiltmc.quilt-loader"
        "com.mumfrey.liteloader"
      ]
    )
  );

  loaderPatch =
    if cfg.loader == "fabric" then
      ''
        loaderFile="fabric-loader-${loaderVersion}.jar"
        cp ${loaderPackage}/share/java/fabric-loader-*.jar "$work/libraries/$loaderFile"
        unzip -p "$work/libraries/$loaderFile" fabric-installer.json | jq -e \
          --arg uid '${uid}' --arg ver "${loaderVersion}" --arg file "$loaderFile" \
          --argjson conflicts '${conflicts}' -f ${./helpers/fabric.jq} > "$work/patches/${uid}.json"
      ''
    else if cfg.loader == "neoforge" then
      ''
        neoDir="$work/libraries/net/neoforged/neoforge/${loaderVersion}"
        mkdir -p "$neoDir"
        installerJar="$neoDir/neoforge-${loaderVersion}-installer.jar"
        cp ${loaderPackage}/share/java/neoforge-*-installer.jar "$installerJar"
        cp ${loaderPackage}/share/java/neoforge-*-universal.jar "$neoDir/neoforge-${loaderVersion}-universal.jar"
        unzip -p "$installerJar" install_profile.json > profile.json
        tool=$(jq -er '.processors[] | select(.args | index("PROCESS_MINECRAFT_JAR")) | .jar' profile.json)
        path=$(jq -er --arg tool "$tool" '.libraries[] | select(.name == $tool) | .downloads.artifact.path' profile.json)
        install -Dm644 "${
          loaderPackage.offlineRepo or loaderPackages.neoforge.offlineRepo
        }/$path" "$work/libraries/$path"
        jq -e \
          --arg uid '${uid}' --arg mc "${cfg.minecraftVersion}" --arg ver "${loaderVersion}" \
          --argjson wrapper '${builtins.toJSON forgeWrapperLib}' \
          --argjson conflicts '${conflicts}' \
          --argjson version "$(unzip -p "$installerJar" version.json)" \
          -f ${./helpers/neoforge.jq} profile.json > "$work/patches/${uid}.json"
      ''
    else
      throw "No bundled Prism component for ${cfg.loader}";
in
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
    passthru.manifest = runCommand "${cfg.pname}-prism-manifest-${cfg.version}.json" { } ''
      hash=$(sha256sum ${instanceCfg} | cut -d' ' -f1)
      ${lib.getExe jq} --arg hash "$hash" '.prism = {"instance.cfg": {sha256: $hash}}' ${manifest} > "$out"
    '';
  }
  ''
    work=$(mktemp -d)
    cp ${instanceCfg} "$work/instance.cfg"
    cp ${mmcPack} "$work/mmc-pack.json"
    ${lib.optionalString (cfg.icon != null) ''
      cp ${lib.escapeShellArg "${cfg.icon}"} "$work/pack."${lib.escapeShellArg (lib.last (lib.splitString "." (baseNameOf (toString cfg.icon))))}
    ''}
    mkdir -p "$work/libraries" "$work/patches"
    ${loaderPatch}
    ${stageClientPayload "$work/minecraft"}
    ${mkReproZip "$out/${cfg.pname}-${cfg.version}.zip"}
  ''
