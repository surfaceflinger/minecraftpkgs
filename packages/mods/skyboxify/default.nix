{ fetchFromGitHub, lib }:

{
  common = {
    license = lib.licenses.gpl3Only;
    purpose = [ "client" ];
  };

  versions."26.3".loaders.fabric = {
    version = "3.6.1";
    src = fetchFromGitHub {
      owner = "Legacy-Visuals-Project";
      repo = "Skyboxify";
      rev = "000cd25e19f8e563b9b2392f483f22c5b78c0d43"; # 3.6.1: Release 3.6.1, no tags
      hash = "sha256-TDDvHpLTjrF1Je04TbpYZ3yIBplrXJCM3KriDjc1onU=";
    };
    gradleInstallFlags = [ ":26.3-fabric:build" ];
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
      find versions/26.3-fabric/build/libs -maxdepth 1 -name '*.jar' -not -name '*-sources.jar' -not -name '*-javadoc.jar' -not -name '*-raw.jar' -exec cp {} $out/share/java/ \;
    '';
  };
}
