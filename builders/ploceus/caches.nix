{
  lib,
  fetchurl,
  linkFarm,
  runCommand,
  jq,
  unzip,
  mojang,
}:

{ minecraftVersion, oslVersion }:

let
  versions = lib.importJSON ./versions.json;
  mc = mojang.getVersion minecraftVersion;

  version =
    versions.versions.${minecraftVersion}
      or (throw "unknown minecraft version ${minecraftVersion}, add it to builders/ploceus/versions.json");

  osl =
    versions.osl.${oslVersion}
      or (throw "unknown OSL version ${oslVersion}, add it to builders/ploceus/versions.json");

  calamus = runCommand "${minecraftVersion}-calamus-gen2-intermediary.tiny" { } ''
    ${unzip}/bin/unzip -p ${fetchurl version.calamus} mappings/mappings.tiny > $out
  '';

  libraries = runCommand "library-upgrades.json" { nativeBuildInputs = [ jq ]; } ''
    jq '{ "gen2": map(.name) }' ${fetchurl version.libraries} > $out
  '';

  oslBase = runCommand "osl-base-versions.json" { nativeBuildInputs = [ jq ]; } ''
    jq --arg ver "${oslVersion}" '
      { "gen2": { ($ver): (map({ (.maven | split(":")[1]): .version }) | add) } }
    ' ${fetchurl osl} > $out
  '';
in
linkFarm "ploceus-loom-cache-${minecraftVersion}" {
  "ornithe-gen2_versions_manifest.json" = fetchurl versions.manifest;
  "osl-base-versions.json" = oslBase;
  "${minecraftVersion}/ornithe-gen2_minecraft_info.json" = fetchurl version.info;
  "${minecraftVersion}/minecraft-details.json" = fetchurl version.details;
  "${minecraftVersion}/library-upgrades.json" = libraries;
  "${minecraftVersion}/calamus-gen2-intermediary-v2.tiny" = calamus;
  "${minecraftVersion}/minecraft-client.jar" = mc.clientJar;
  "${minecraftVersion}/minecraft-server.jar" = mc.serverJar;
  "${minecraftVersion}/osl-versions.json" = ./osl-versions/${minecraftVersion}.json;
}
