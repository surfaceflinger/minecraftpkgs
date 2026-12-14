{ fetchFromGitHub, lib }:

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
    license = lib.licenses.lgpl3Only;
    purpose = [ "client" ];
    fabricApiVersion = "0.166.2+26.3";
  };

  versions."26.3" = {
    common = {
      version = "0.7.1+beta.1+26.3";
      src = fetchFromGitHub {
        owner = "coredex-source";
        repo = "AnimaticaRefabricated";
        rev = "35630d62638eb1b6639b4a3d2dd6ca990681c90d"; # 0.7.1+beta.1: main head
        hash = "sha256-nOoZY0k/yc4h7713WuKkUi/SOfZCgaxHu3xw+u0X75E=";
      };
    };

    loaders = {
      fabric = {
        gradleInstallFlags = [ ":26.3-fabric:build" ];
        postConfigureExtra = stonecutterInit;
        patches = [ ./patches/fabric.patch ];
        postInstall = ''
          mkdir -p $out/share/java
          find versions/26.3-fabric/build/libs -maxdepth 1 -name '*.jar' -not -name '*-sources.jar' -not -name '*-javadoc.jar' -not -name '*-raw.jar' -exec cp {} $out/share/java/ \;
        '';
      };

      neoforge = {
        gradleInstallFlags = [ ":26.3-neoforge:build" ];
        postConfigureExtra = stonecutterInit;
        patches = [ ./patches/neoforge.patch ];
        postInstall = ''
          mkdir -p $out/share/java
          find versions/26.3-neoforge/build/libs -maxdepth 1 -name '*.jar' -not -name '*-sources.jar' -not -name '*-javadoc.jar' -not -name '*-raw.jar' -exec cp {} $out/share/java/ \;
        '';
      };
    };
  };
}
