{
  fabricAndNeoForge,
  fetchFromGitHub,
  lib,
}:

{
  common = {
    license = lib.licenses.mit;
    purpose = [ "client" ];
  };

  versions."26.3" = {
    common = {
      version = "2.2.9+26.3";
      src = fetchFromGitHub {
        owner = "FlashyReese";
        repo = "reeses-sodium-options";
        tag = "mc26.3-2.2.9";
        hash = "sha256-WaUzCtM+Uoy3R/ZgibUVOgLrJO4jnlM+zoiBVkqdQzo=";
      };
      gradleFlags = [ "-Pbuild.release=true" ];
      excludeJars = [ "*-dev.jar" ];
    };

    loaders = fabricAndNeoForge (
      loader: other: {
        withLoomCache = true;
        gradleInstallFlags = [ ":${loader}:shadowJar" ];
        postPatch = ''
          sed -i '/^include("${other}")$/d' settings.gradle.kts
        '';
        jarDir = "${loader}/build/libs";
      }
    );
  };
}
