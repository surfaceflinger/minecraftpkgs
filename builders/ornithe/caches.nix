{
  lib,
  fetchurl,
  linkFarm,
  runCommand,
  unzip,
  mojang,
}:

{ minecraftVersion }:

let
  versions = lib.importJSON ./versions.json;
  mc = mojang.getVersion minecraftVersion;
  calamusSpec =
    versions.calamus.${minecraftVersion}
      or (throw "unknown calamus version ${minecraftVersion}, add it to builders/ornithe/versions.json");
  calamusTiny = runCommand "${minecraftVersion}-calamus-v2.tiny" { } ''
    ${unzip}/bin/unzip -p ${fetchurl calamusSpec} mappings/mappings.tiny > $out
  '';
in
linkFarm "ornithe-loom-cache-${minecraftVersion}" {
  "version_manifest.json" = mojang.launcherManifest;
  "versions_manifest.json" = mojang.launcherManifest;
  "mojang_versions_manifest.json" = mojang.launcherManifest;
  "${minecraftVersion}/minecraft-client.jar" = mc.clientJar;
  "${minecraftVersion}/minecraft-server.jar" = mc.serverJar;
  "${minecraftVersion}/minecraft-info.json" = mc.manifestFile;
  "${minecraftVersion}/mojang_minecraft_info.json" = mc.manifestFile;
  "${minecraftVersion}/calamus-v2.tiny" = calamusTiny;
  "${minecraftVersion}/calamus-v2.nest" = builtins.toFile "calamus-v2.nest" "";
}
