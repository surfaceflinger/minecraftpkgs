{
  fetchFromGitHub,
  lib,
  gradleJdk25,
}:

let
  stonecutterInit = ''
    if [ -f stonecutter.gradle.kts ]; then
      for f in "$GRADLE_USER_HOME"/init.d/*-init.gradle; do
        sed -i 's/gradle.projectsLoaded {/gradle.projectsEvaluated {/' "$f"
      done
    fi
  '';
in
{
  common = {
    license = lib.licenses.mit;
    purpose = [ "client" ];
  };

  versions."26.3" = {
    common = {
      version = "2.3.1+26.3";
      src = fetchFromGitHub {
        owner = "PuzzleMC";
        repo = "Puzzle";
        rev = "ab45b33cf58acdb0f5b8903f5eaebfc072ff6dfc"; # 2.3.1+26.3: multiversion head, no 26.3 tag
        hash = "sha256-XDgqGpRcivnBfUMGLjpuo/V+Jj2vL4cULXUXGPYxxCA=";
      };
      postConfigureExtra = stonecutterInit;
    };

    loaders = {
      fabric = {
        buildJdk = gradleJdk25;
        gradleFlags = [
          "--no-configuration-cache"
          "-Porg.gradle.java.installations.paths=${gradleJdk25}"
          "-Porg.gradle.java.installations.auto-detect=false"
        ];
        gradleInstallFlags = [ ":26.3-fabric:build" ];
        patches = [ ./patches/fabric.patch ];
        postInstall = ''
          mkdir -p $out/share/java
          find versions/26.3-fabric/build/libs -maxdepth 1 -name '*.jar' -not -name '*-sources.jar' -not -name '*-javadoc.jar' -not -name '*-raw.jar' -exec cp {} $out/share/java/ \;
        '';
      };

      neoforge = {
        gradleFlags = [ "--no-configuration-cache" ];
        gradleInstallFlags = [ ":26.3-neoforge:build" ];
        patches = [ ./patches/neoforge.patch ];
        postInstall = ''
          mkdir -p $out/share/java
          find versions/26.3-neoforge/build/libs -maxdepth 1 -name '*.jar' -not -name '*-sources.jar' -not -name '*-javadoc.jar' -not -name '*-raw.jar' -exec cp {} $out/share/java/ \;
        '';
      };
    };
  };
}
