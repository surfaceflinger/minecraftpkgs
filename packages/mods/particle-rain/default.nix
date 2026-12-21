{
  fetchFromGitHub,
  lib,
  gradle_9_7,
}:

{
  common = {
    license = lib.licenses.mit;
    purpose = [ "client" ];
    fabricApiVersion = "0.166.2+26.3";
  };

  versions."26.3" = {
    common = {
      version = "4.0.5";
      src = fetchFromGitHub {
        owner = "PigCart";
        repo = "particle-rain";
        tag = "v4.0.5";
        hash = "sha256-NlInjZ2FNw6GaflHRSQuz5KwRvx1a2IqBx9pDDzimNs=";
      };
    };

    loaders = {
      fabric = {
        gradleInstallFlags = [ ":26.3-fabric:assemble" ];
        postConfigureExtra = ''
          if [ -f stonecutter.gradle.kts ]; then
            for f in "$GRADLE_USER_HOME"/init.d/*-init.gradle; do
              sed -i 's/gradle.projectsLoaded {/gradle.projectsEvaluated {/' "$f"
            done
          fi
        '';
        patches = [ ./patches/particle-fabric.patch ];
        postPatch = ''
          sed -i 's/0.161.0+26.3/0.166.2+26.3/' stonecutter.properties.toml
        '';
        postInstall = ''
          mkdir -p $out/share/java
          find versions/26.3-fabric/build/libs -maxdepth 1 -name '*.jar' -not -name '*-sources.jar' -not -name '*-javadoc.jar' -not -name '*-raw.jar' -exec cp {} $out/share/java/ \;
        '';
      };

      neoforge = {
        gradle = gradle_9_7;
        gradleInstallFlags = [ ":26.3-neoforge:assemble" ];
        postConfigureExtra = ''
          if [ -f stonecutter.gradle.kts ]; then
            for f in "$GRADLE_USER_HOME"/init.d/*-init.gradle; do
              sed -i 's/gradle.projectsLoaded {/gradle.projectsEvaluated {/' "$f"
            done
          fi
        '';
        patches = [ ./patches/particle-neoforge.patch ];
        postInstall = ''
          mkdir -p $out/share/java
          find versions/26.3-neoforge/build/libs -maxdepth 1 -name '*.jar' -not -name '*-sources.jar' -not -name '*-javadoc.jar' -not -name '*-raw.jar' -exec cp {} $out/share/java/ \;
        '';
      };
    };
  };
}
