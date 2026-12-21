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
  };

  versions."26.3" = {
    common = {
      version = "4.7.1+26.3";
      src = fetchFromGitHub {
        owner = "decce6";
        repo = "Ixeris";
        tag = "4.7.1";
        hash = "sha256-1z3x4QIn/mTmEIDtB+3ds5yIiAAqLTKpm0Jr1lRWGi8=";
      };
      gradleFlags = [ "--no-configuration-cache" ];
      postConfigureExtra = stonecutterInit;
    };

    loaders = {
      fabric = {
        gradleInstallFlags = [ ":26.3-fabric:shadowJar" ];
        patches = [ ./patches/fabric.patch ];
        postInstall = ''
          mkdir -p $out/share/java
          cp versions/26.3-fabric/build/libs/Ixeris-4.7.1+26.3-fabric.jar $out/share/java/
        '';
      };

      neoforge = {
        gradleInstallFlags = [ ":26.3-neoforge:jijShadowJar" ];
        patches = [ ./patches/neoforge.patch ];
        postInstall = ''
          mkdir -p $out/share/java
          cp versions/26.3-neoforge/build/libs/Ixeris-4.7.1+26.3-neoforge.jar $out/share/java/
        '';
      };
    };
  };
}
