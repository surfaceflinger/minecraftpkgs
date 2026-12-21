{
  fetchFromGitHub,
  lib,
  callPackage,
  buildGradlePackage,
  gradleJdk21,
  gradleJdk25,
  gradle_9,
}:

let
  commonBuild =
    callPackage ../../../builders/neoforge/build.nix
      {
        inherit
          buildGradlePackage
          gradleJdk21
          gradleJdk25
          gradle_9
          ;
      }
      {
        pname = "zoomify";
        version = "2.17.2+mc26.3";
        license = lib.licenses.lgpl3Only;
        purpose = [ "client" ];
        src = fetchFromGitHub {
          owner = "isXander";
          repo = "Zoomify";
          tag = "2.17.2";
          hash = "sha256-dCanUMtyoUuSJdaXBPb6xBwewWgBXq0Vamsoo+vCHFg=";
        };
        lockFile = ./locks/neoforge-26_3.lock;
        minecraftVersion = "26.3";
        withLoomCache = true;
        withNeoGradleCache = true;
        gradleFlags = [ "--no-configuration-cache" ];
        gradleInstallFlags = [ ":26.3:build" ];
        postConfigureExtra = ''
          if [ -f stonecutter.gradle.kts ]; then
            for f in "$GRADLE_USER_HOME"/init.d/*-init.gradle; do
              sed -i 's/gradle.projectsLoaded {/gradle.projectsEvaluated {/' "$f"
            done
          fi
        '';
        patches = [ ./patches/common.patch ];
        postInstall = ''
          mkdir -p $out/share/java
          cp versions/26.3/build/libs/zoomify-2.17.2+mc26.3-universal.jar $out/share/java/
        '';
      };
in
{
  lockTarget = commonBuild;

  common = {
    license = lib.licenses.lgpl3Only;
    purpose = [ "client" ];
  };

  versions."26.3" = {
    common.version = "2.17.2+mc26.3";

    loaders = {
      fabric.prebuilt = {
        src = "${commonBuild}/share/java/zoomify-2.17.2+mc26.3-universal.jar";
        name = "zoomify-2.17.2+mc26.3-universal.jar";
      };

      neoforge.prebuilt = {
        src = "${commonBuild}/share/java/zoomify-2.17.2+mc26.3-universal.jar";
        name = "zoomify-2.17.2+mc26.3-universal.jar";
      };
    };
  };
}
