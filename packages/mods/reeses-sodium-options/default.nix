{
  fetchFromGitHub,
  lib,
  gradleJdk25,
}:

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
    };

    loaders = {
      fabric = {
        buildJdk = gradleJdk25;
        gradleFlags = [
          "-Pbuild.release=true"
          "-Porg.gradle.java.installations.paths=${gradleJdk25}"
          "-Porg.gradle.java.installations.auto-detect=false"
        ];
        gradleInstallFlags = [ ":fabric:shadowJar" ];
        postPatch = ''
          sed -i '/^include("neoforge")$/d' settings.gradle.kts
        '';
        postInstall = ''
          mkdir -p $out/share/java
          find fabric/build/libs -maxdepth 1 -name '*.jar' -not -name '*-dev.jar' -not -name '*-sources.jar' -not -name '*-javadoc.jar' -not -name '*-raw.jar' -exec cp {} $out/share/java/ \;
        '';
      };

      neoforge = {
        withLoomCache = true;
        gradleFlags = [ "-Pbuild.release=true" ];
        gradleInstallFlags = [ ":neoforge:shadowJar" ];
        postPatch = ''
          sed -i '/^include("fabric")$/d' settings.gradle.kts
        '';
        postInstall = ''
          mkdir -p $out/share/java
          find neoforge/build/libs -maxdepth 1 -name '*.jar' -not -name '*-dev.jar' -not -name '*-sources.jar' -not -name '*-javadoc.jar' -not -name '*-raw.jar' -exec cp {} $out/share/java/ \;
        '';
      };
    };
  };
}
