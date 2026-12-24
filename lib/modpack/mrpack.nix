{
  lib,
  formats,
  jq,
  mkReproZip,
  runCommand,
  zip,
  cfg,
  loaderKey,
  manifest,
  stageClientPayload,
}:

let
  json = formats.json { };
  index = json.generate "modrinth.index.json" (
    {
      formatVersion = 1;
      game = "minecraft";
      versionId = cfg.version;
      inherit (cfg) name;
      files = [ ];
      dependencies = {
        minecraft = cfg.minecraftVersion;
        ${loaderKey} = cfg.loaderVersion;
      };
    }
    // lib.optionalAttrs (cfg.notes != "") { summary = cfg.notes; }
  );
in
runCommand "${cfg.pname}-mrpack-${cfg.version}"
  {
    pname = "${cfg.pname}-mrpack";
    inherit (cfg) version;
    nativeBuildInputs = [
      jq
      zip
    ];
    meta.description = "${cfg.name} client .mrpack for Minecraft ${cfg.minecraftVersion}";
    passthru.manifest = manifest;
  }
  ''
    work=$(mktemp -d)
    ${lib.optionalString (cfg.icon != null) ''cp ${lib.escapeShellArg "${cfg.icon}"} "$work/icon.png"''}
    ${stageClientPayload "$work/overrides"}
    install -m644 ${index} "$work/modrinth.index.json"
    ${lib.optionalString cfg.autoVersion ''
      hash=$(cd "$work" && find . -type f -print0 | LC_ALL=C sort -z | xargs -0 sha256sum | sha256sum | cut -c1-8)
      jq --arg v "${cfg.version}+$hash" '.versionId = $v' ${index} > "$work/modrinth.index.json"
    ''}
    ${mkReproZip "$out/${cfg.pname}-${cfg.version}.mrpack"}
  ''
