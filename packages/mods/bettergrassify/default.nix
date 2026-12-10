{
  fetchFromGitHub,
  lib,
  gradle_9_7,
}:

{
  common = {
    license = lib.licenses.asl20;
    purpose = [ "client" ];
    fabricApiVersion = "0.166.2+26.3";
  };

  versions."26.3".loaders.fabric = {
    version = "1.8.8+fabric.26.3";
    src = fetchFromGitHub {
      owner = "UltimatChamp";
      repo = "BetterGrassify";
      tag = "1.8.8+fabric.26.3";
      hash = "sha256-zWo5IwJwkZhbkOJNsoM1rj2MnJ7bS9lXbU0Uxz6wCXI=";
    };
    gradle = gradle_9_7;
    gradleInstallFlags = [ ":26.3:build" ];
    postConfigureExtra = ''
      if [ -f stonecutter.gradle.kts ]; then
        for f in "$GRADLE_USER_HOME"/init.d/*-init.gradle; do
          sed -i 's/gradle.projectsLoaded {/gradle.projectsEvaluated {/' "$f"
        done
      fi
    '';
    patches = [ ./patches/fabric.patch ];
    postInstall = ''
      mkdir -p $out/share/java
      find versions/26.3/build/libs -maxdepth 1 -name '*.jar' -not -name '*-sources.jar' -not -name '*-javadoc.jar' -not -name '*-raw.jar' -exec cp {} $out/share/java/ \;
    '';
  };
}
