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
      version = "4.0.4";
      src = fetchFromGitHub {
        owner = "PigCart";
        repo = "particle-rain";
        tag = "v4.0.4";
        hash = "sha256-20MBzORVMv0yveVoCey28tv4ROXsTGPk39Q1wCVSyNY=";
      };
    };

    loaders = {
      fabric = {
        gradle = gradle_9_7;
        gradleInstallFlags = [ ":26.3-fabric:assemble" ];
        postConfigureExtra = ''
          if [ -f stonecutter.gradle.kts ]; then
            for f in "$GRADLE_USER_HOME"/init.d/*-init.gradle; do
              sed -i 's/gradle.projectsLoaded {/gradle.projectsEvaluated {/' "$f"
            done
          fi
        '';
        postPatch = ''
          patch -p1 < ${./particle-fabric.patch}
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
        postPatch = ''
          patch -p1 < ${./particle-neoforge.patch}
        '';
        postInstall = ''
          mkdir -p $out/share/java
          find versions/26.3-neoforge/build/libs -maxdepth 1 -name '*.jar' -not -name '*-sources.jar' -not -name '*-javadoc.jar' -not -name '*-raw.jar' -exec cp {} $out/share/java/ \;
        '';
      };
    };
  };
}
