{
  lib,
  fetchurl,
  linkFarm,
  runCommand,
  unzip,
  mojang,
}:

{
  minecraftVersion,
  fabricApiVersion ? null,
}:

let
  versions = lib.importJSON ./versions.json;
  mc = mojang.getVersion minecraftVersion;

  fabricApi =
    if fabricApiVersion == null then
      null
    else
      versions.fabricApi.${fabricApiVersion}
        or (throw "unknown fabric-api version ${fabricApiVersion}, add it to builders/fabric/versions.json");

  intermediary = versions.intermediary.${minecraftVersion} or null;
  intermediaryTiny = runCommand "${minecraftVersion}-intermediary-v2.tiny" { } ''
    ${unzip}/bin/unzip -p ${fetchurl intermediary} mappings/mappings.tiny > $out
  '';
in
linkFarm "fabric-loom-cache-${minecraftVersion}" (
  {
    "version_manifest.json" = mojang.launcherManifest;
    "versions_manifest.json" = mojang.launcherManifest;
    "mojang_versions_manifest.json" = mojang.launcherManifest;
    "${minecraftVersion}/minecraft-client.jar" = mc.clientJar;
    "${minecraftVersion}/minecraft-server.jar" = mc.serverJar;
    "${minecraftVersion}/minecraft-info.json" = mc.manifestFile;
    "${minecraftVersion}/mojang_minecraft_info.json" = mc.manifestFile;
  }
  // lib.optionalAttrs (intermediary != null) {
    "${minecraftVersion}/intermediary-v2.tiny" = intermediaryTiny;
  }
  // lib.optionalAttrs (fabricApi != null) (
    {
      "fabric-api/fabric-api-${fabricApiVersion}.pom" = fetchurl { inherit (fabricApi) url sha256; };
    }
    // lib.optionalAttrs (fabricApi ? deprecated) {
      "fabric-api/fabric-api-deprecated-${fabricApiVersion}.pom" = fetchurl fabricApi.deprecated;
    }
  )
)
