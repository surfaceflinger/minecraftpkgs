{ fetchFromGitHub, lib }:

{
  common = {
    license = lib.licenses.mit;
    purpose = [ "client" ];
    fabricApiVersion = "0.166.2+26.3";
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

    loaders = {
      fabric = {
        gradleInstallFlags = [ ":fabric:shadowJar" ];
        postPatch = ''
          sed -i '/^include("neoforge")$/d' settings.gradle.kts
        '';
        jarDir = "fabric/build/libs";
      };

      neoforge = {
        withLoomCache = true;
        gradleInstallFlags = [ ":neoforge:shadowJar" ];
        postPatch = ''
          sed -i '/^include("fabric")$/d' settings.gradle.kts
        '';
        jarDir = "neoforge/build/libs";
      };
    };
  };
}
