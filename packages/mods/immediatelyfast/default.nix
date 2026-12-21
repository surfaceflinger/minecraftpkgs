{
  fetchFromGitHub,
  lib,
  gradleJdk25,
}:

{
  common = {
    license = lib.licenses.lgpl3Plus;
    purpose = [ "client" ];
  };

  versions."26.3" = {
    common = {
      version = "1.17.2+26.3";
      src = fetchFromGitHub {
        owner = "RaphiMC";
        repo = "ImmediatelyFast";
        tag = "v1.17.2";
        hash = "sha256-lKO3LIIPzqCFzugDHWtK3pnl4RaVXibWvu3z82EPtIg=";
      };
    };

    loaders = {
      fabric = {
        buildJdk = gradleJdk25;
        gradleFlags = [
          "-Porg.gradle.java.installations.paths=${gradleJdk25}"
          "-Porg.gradle.java.installations.auto-detect=false"
        ];
        gradleInstallFlags = [ ":fabric:assemble" ];
        postPatch = ''
          sed -i '/^include(":neoforge")$/d' settings.gradle
        '';
        postInstall = ''
          mkdir -p $out/share/java
          find fabric/build/libs -maxdepth 1 -name '*.jar' -not -name '*-sources.jar' -not -name '*-javadoc.jar' -not -name '*-raw.jar' -exec cp {} $out/share/java/ \;
        '';
      };

      neoforge = {
        withLoomCache = true;
        gradleInstallFlags = [ ":neoforge:assemble" ];
        postPatch = ''
          sed -i '/^include(":fabric")$/d' settings.gradle
        '';
        postInstall = ''
          mkdir -p $out/share/java
          find neoforge/build/libs -maxdepth 1 -name '*.jar' -not -name '*-sources.jar' -not -name '*-javadoc.jar' -not -name '*-raw.jar' -exec cp {} $out/share/java/ \;
        '';
      };
    };
  };
}
