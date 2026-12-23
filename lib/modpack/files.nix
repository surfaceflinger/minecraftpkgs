{
  lib,
  formats,
  mojang,
  writeText,
}:
cfg: side: relPath: f:

let
  packName = cfg.name;
  badPath = builtins.any (
    part:
    builtins.elem part [
      ""
      "."
      ".."
    ]
  ) (lib.splitString "/" relPath);
  logicalPath = lib.removePrefix "config/modpack_defaults/" relPath;
  root = builtins.head (lib.splitString "/" logicalPath);
  reserved = [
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
    f.source
    f.text
    f.settings
  ];
  fileName = lib.strings.sanitizeDerivationName (baseNameOf relPath);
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
assert lib.assertMsg (
  relPath == logicalPath
  || (root != "modpack_defaults" && !lib.hasPrefix "config/modpack_defaults/" logicalPath)
) "modpack '${packName}': nested Config Manager defaults at '${relPath}'";
assert lib.assertMsg (
  !builtins.elem root reserved
) "modpack '${packName}': files.\"${relPath}\" uses reserved path '${root}'";
assert lib.assertMsg (relPath != "config/modpack_defaults/config/fabric_loader_dependencies.json")
  "modpack '${packName}': Fabric Loader needs config/fabric_loader_dependencies.json before Config Manager starts";
assert lib.assertMsg (sourcesSet == 1)
  "modpack '${packName}': files.\"${relPath}\" must set exactly one of `source`, `text`, or `settings`";
if f.source != null then
  f.source
else if f.text != null then
  writeText fileName f.text
else if fmt == "fabric-deps" then
  # Fabric Loader's streaming parser requires `"version"` as the first JSON key.
  writeText fileName ''
    {
      "version": ${builtins.toJSON (f.settings.version or 1)},
      "overrides": ${builtins.toJSON (f.settings.overrides or { })}
    }
  ''
else if fmt == "json" then
  (formats.json { }).generate fileName f.settings
else if fmt == "toml" then
  (formats.toml { }).generate fileName f.settings
else if fmt == "properties" then
  (formats.javaProperties { }).generate fileName (lib.mapAttrs (_: strVal) f.settings)
else if side == "client" && logicalPath == "options.txt" then
  # Resource pack directories and the client's data version are only available at build time.
  {
    inherit (f) settings;
  }
  // lib.optionalAttrs (!(f.settings ? version)) {
    inherit (mojang.getVersion cfg.minecraftVersion) clientJar;
  }
else
  writeText fileName (
    lib.concatStringsSep "\n" (
      lib.mapAttrsToList (
        k: v: "${k}:${if builtins.isList v then builtins.toJSON v else strVal v}"
      ) f.settings
    )
    + "\n"
  )
