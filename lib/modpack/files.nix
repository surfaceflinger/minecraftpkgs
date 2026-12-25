{
  lib,
  formats,
  mojang,
  writeText,
}:
cfg: side: relPath: fileSpec:

let
  packName = cfg.name;
  fileName = lib.strings.sanitizeDerivationName (baseNameOf relPath);
  logicalPath = lib.removePrefix "config/modpack_defaults/" relPath;
  topLevelDir = builtins.head (lib.splitString "/" logicalPath);

  hasInvalidPathSegment = builtins.any (
    part:
    builtins.elem part [
      ""
      "."
      ".."
    ]
  ) (lib.splitString "/" relPath);

  isNestedConfigManagerPath =
    relPath != logicalPath
    && (topLevelDir == "modpack_defaults" || lib.hasPrefix "config/modpack_defaults/" logicalPath);

  reservedDirs = [
    "mods"
    "datapacks"
    "resourcepacks"
    "shaderpacks"
  ]
  ++ lib.optionals (side == "server") [
    "loader"
    ".minecraftpkgs-links.json"
  ];

  sourcesSet = lib.count (x: x != null) [
    fileSpec.source
    fileSpec.text
    fileSpec.settings
  ];

  inferFormat =
    if fileSpec.format != null then
      fileSpec.format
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

  formatScalar = v: if builtins.isBool v then lib.boolToString v else toString v;

  renderColonLines =
    settings:
    lib.concatStringsSep "\n" (
      lib.mapAttrsToList (
        k: v: "${k}:${if builtins.isList v then builtins.toJSON v else formatScalar v}"
      ) settings
    )
    + "\n";

  renderSettings =
    let
      fmt = inferFormat;
    in
    if fmt == "fabric-deps" then
      # Fabric Loader's streaming parser requires `"version"` as the first JSON key.
      writeText fileName ''
        {
          "version": ${builtins.toJSON (fileSpec.settings.version or 1)},
          "overrides": ${builtins.toJSON (fileSpec.settings.overrides or { })}
        }
      ''
    else if fmt == "json" then
      (formats.json { }).generate fileName fileSpec.settings
    else if fmt == "toml" then
      (formats.toml { }).generate fileName fileSpec.settings
    else if fmt == "properties" then
      (formats.javaProperties { }).generate fileName (lib.mapAttrs (_: formatScalar) fileSpec.settings)
    else if side == "client" && logicalPath == "options.txt" then
      # Deferred build-time contract: lib/modpack/helpers/verify-modpack.py detects a JSON object (vs store path string)
      # for client options.txt so it can read world_version from clientJar and expand multi-zip pack IDs.
      {
        inherit (fileSpec) settings;
      }
      // lib.optionalAttrs (!(fileSpec.settings ? version)) {
        inherit (mojang.getVersion cfg.minecraftVersion) clientJar;
      }
    else
      writeText fileName (renderColonLines fileSpec.settings);
in
assert lib.assertMsg (
  !hasInvalidPathSegment
) "modpack '${packName}': invalid relative file path '${relPath}'";
assert lib.assertMsg (
  !isNestedConfigManagerPath
) "modpack '${packName}': nested Config Manager defaults at '${relPath}'";
assert lib.assertMsg (
  !builtins.elem topLevelDir reservedDirs
) "modpack '${packName}': files.\"${relPath}\" uses reserved path '${topLevelDir}'";
assert lib.assertMsg (relPath != "config/modpack_defaults/config/fabric_loader_dependencies.json")
  "modpack '${packName}': Fabric Loader needs config/fabric_loader_dependencies.json before Config Manager starts";
assert lib.assertMsg (sourcesSet == 1)
  "modpack '${packName}': files.\"${relPath}\" must set exactly one of `source`, `text`, or `settings`";
if fileSpec.source != null then
  fileSpec.source
else if fileSpec.text != null then
  writeText fileName fileSpec.text
else
  renderSettings
