{
  lib,
  pkgs,
  formats,
  global-datapacks,
  mk-servers-dat,
  runCommand,
  legacyPackages,
  loaderPackages,
  loaderIds,
  packFileName,
}:
{ config, ... }:

let
  inherit (lib.types)
    attrsOf
    bool
    enum
    int
    lines
    listOf
    nullOr
    package
    path
    str
    submodule
    ;
  json = formats.json { };
  req = type: lib.mkOption { inherit type; };
  opt = type: default: lib.mkOption { inherit type default; };

  mcPkgs = legacyPackages.${config.minecraftVersion} or { };
  loaderMods = mcPkgs.${config.loader} or { };
  defaultLoaders = {
    fabric = loaderPackages.fabric-loader;
    inherit (loaderPackages) neoforge;
  };

  pkgType = nullOr (lib.types.addCheck path (x: lib.isDerivation x || builtins.isPath x));

  file = submodule {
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
      settings = opt (nullOr json.type) null;
      format = opt (nullOr (enum [
        "json"
        "fabric-deps"
        "toml"
        "properties"
        "colon"
      ])) null;
    };
  };

  server = submodule {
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

  servers = json.generate "servers.json" (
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
    }) config.servers
  );
  resourcePacks = builtins.filter (v: v != null) (builtins.attrValues config.resourcepacks);
  packIds = map (pkg: "file/${packFileName pkg}");
  generated = f: f.text == null && f.source == null;
  incompatible = builtins.filter (pkg: pkg.allowIncompatible or false) resourcePacks;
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
        source = lib.mkDefault (
          runCommand "servers.dat" { } "${lib.getExe mk-servers-dat} ${servers} $out"
        );
      };
      "options.txt" = lib.mkIf (resourcePacks != [ ] || config.extraResourcePacks != [ ]) {
        settings = lib.mkIf (generated config.files."options.txt") {
          resourcePacks = lib.mkDefault ([ "vanilla" ] ++ packIds resourcePacks ++ config.extraResourcePacks);
          incompatibleResourcePacks = lib.mkIf (incompatible != [ ]) (packIds incompatible);
        };
      };
      "config/iris.properties" = lib.mkIf (config.activeShaderpack != null) {
        settings = lib.mkIf (generated config.files."config/iris.properties") {
          shaderPack = lib.mkDefault config.activeShaderpack;
        };
      };
    };
  };

  options = {
    name = req str;
    pname = opt str (
      lib.strings.sanitizeDerivationName (
        lib.toLower (builtins.replaceStrings [ " " ] [ "-" ] config.name)
      )
    );
    version = req str;
    autoVersion = opt bool true;
    notes = opt str "";
    icon = opt (nullOr path) null;
    minecraftVersion = req str;
    loader = req (enum (builtins.attrNames loaderIds));
    loaderPackage = opt (nullOr package) (defaultLoaders.${config.loader} or null);
    loaderVersion = opt str (
      config.loaderPackage.version
        or (throw "modpack '${config.name}': no default loaderVersion for '${config.loader}'; set it explicitly")
    );
    configManager = {
      enable = opt bool true;
      package = opt (nullOr package) (loaderMods.configmanager or null);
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
    extraResourcePacks = opt (listOf str) [ ];
    activeShaderpack = opt (nullOr str) null;
    # Compatibility packs can depend on another entry in the same option.
    datapacks = opt (lib.types.lazyAttrsOf pkgType) { };
    datapackRequirements = opt (lib.types.lazyAttrsOf (
      lib.types.coercedTo str lib.singleton (listOf str)
    )) { };
    files = opt (attrsOf file) { };
    servers = opt (listOf server) [ ];
  }
  // lib.genAttrs [ "mods" "clientMods" "serverMods" "resourcepacks" "shaderpacks" ] (
    _: opt (attrsOf pkgType) { }
  );
}
