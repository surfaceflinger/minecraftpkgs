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
      version = "0.7.0+beta.4";
      src = fetchFromGitHub {
        owner = "coredex-source";
        repo = "AnimaticaRefabricated";
        tag = "0.7.0+beta.4";
        hash = "sha256-GGVDOjQqAx7nncRri2WAntUMB0M/FPCLeSwe9pBCOXM=";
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
