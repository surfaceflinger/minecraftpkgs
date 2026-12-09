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
      version = "0.3.3";
      src = fetchFromGitHub {
        owner = "PigCart";
        repo = "cosy-critters";
        tag = "v0.3.3";
        hash = "sha256-ea+FnUFGyB4qVyaNNkZvKmSwOryjc1tJT/OneyIFtyA=";
      };
    };

    loaders.fabric = {
      gradle = gradle_9_7;
      gradleInstallFlags = [ ":26.3-fabric:assemble" ];
      postPatch = ''
        patch -p1 < ${./cosy-fabric.patch}
      '';
      postConfigureExtra = ''
        if [ -f stonecutter.gradle.kts ]; then
          for f in "$GRADLE_USER_HOME"/init.d/*-init.gradle; do
            sed -i 's/gradle.projectsLoaded {/gradle.projectsEvaluated {/' "$f"
          done
        fi
      '';
      postInstall = ''
        mkdir -p $out/share/java
        find versions/26.3-fabric/build/libs -maxdepth 1 -name '*.jar' -not -name '*-sources.jar' -not -name '*-javadoc.jar' -not -name '*-raw.jar' -exec cp {} $out/share/java/ \;
      '';
    };
  };
}
