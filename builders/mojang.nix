{ fetchurl, minecraftManifests }:

let
  launcherManifest = minecraftManifests + "/data/version_manifest_v2.json";

  getVersion =
    minecraftVersion:
    let
      manifestFile = minecraftManifests + "/data/versions/${minecraftVersion}.json";
    in
    if builtins.pathExists manifestFile then
      let
        manifest = builtins.fromJSON (builtins.readFile manifestFile);
      in
      {
        inherit manifestFile manifest;
        clientJar = fetchurl { inherit (manifest.downloads.client) url sha1; };
        serverJar = fetchurl { inherit (manifest.downloads.server) url sha1; };
      }
    else
      throw "unknown minecraft version ${minecraftVersion}, not present in minecraft-manifests";
in
{
  inherit launcherManifest getVersion;
}
