{ fetchurl }:

let
  launcherManifest = fetchurl {
    url = "https://piston-meta.mojang.com/mc/game/version_manifest_v2.json";
    hash = "sha256-PMTPyMmPIGBdXC8Z7B+FcHj9T6J7kGKqgky8MhFho44=";
  };

  versionManifests = {
    "26.3" = {
      url = "https://piston-meta.mojang.com/v1/packages/4142ce6c33c3325c3da35162a1db19d4dc8b4677/26.3.json";
      sha256 = "sha256-3uMVm+hRht1YMiFMaZggjzYWQiLe7v/NraOIu8hD4bs=";
    };
    "1.20.2" = {
      url = "https://piston-meta.mojang.com/v1/packages/2b1c2be7cf1d1137b77716962b71e147b614c50c/1.20.2.json";
      sha256 = "sha256-70AoHOZuuixgnKAe4huGPJ35AB9Ma7+JVLkKn6vzHsI=";
    };
    "1.8.9" = {
      url = "https://piston-meta.mojang.com/v1/packages/d546f1707a3f2b7d034eece5ea2e311eda875787/1.8.9.json";
      sha256 = "sha256-NBr19HprW8E3v+aB9PNTPggQQSkKq7+dfr6umIHedo8=";
    };
  };

  getVersion =
    minecraftVersion:
    let
      spec =
        versionManifests.${minecraftVersion}
          or (throw "unknown minecraft version ${minecraftVersion}, add it to builders/mojang.nix");
      manifestFile = builtins.fetchurl spec;
      manifest = builtins.fromJSON (builtins.readFile manifestFile);
    in
    {
      inherit manifestFile manifest;
      clientJar = fetchurl { inherit (manifest.downloads.client) url sha1; };
      serverJar = fetchurl { inherit (manifest.downloads.server) url sha1; };
    };
in
{
  inherit launcherManifest getVersion;
}
