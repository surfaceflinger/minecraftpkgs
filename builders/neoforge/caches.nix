{
  lib,
  stdenv,
  fetchurl,
  linkFarm,
  mojang,
  minecraftVersion ? "26.3",
}:

let
  mc = mojang.getVersion minecraftVersion;
  osName = if stdenv.hostPlatform.isDarwin then "osx" else "linux";

  libraryAllowed =
    library:
    if !(library ? rules) then
      true
    else
      lib.foldl' (
        acc: rule:
        if !(rule ? os) || (rule.os.name or null) == osName then rule.action == "allow" else acc
      ) false library.rules;

  libraryArtifacts = builtins.listToAttrs (
    map (
      library:
      let
        art = library.downloads.artifact;
      in
      lib.nameValuePair art.path (fetchurl { inherit (art) url sha1; })
    ) (builtins.filter (l: libraryAllowed l && lib.hasAttrByPath [ "downloads" "artifact" ] l) mc.manifest.libraries)
  );
in
linkFarm "neoform-runtime-artifacts-${minecraftVersion}" (
  libraryArtifacts
  // {
    "minecraft_launcher_manifest.json" = mojang.launcherManifest;
    "minecraft_${minecraftVersion}_version_manifest.json" = mc.manifestFile;
    "minecraft_${minecraftVersion}_client.jar" = mc.clientJar;
    "minecraft_${minecraftVersion}_server.jar" = mc.serverJar;
  }
)
