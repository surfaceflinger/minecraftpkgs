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
        pname = "controlify";
        version = "4.0.0";
        license = lib.licenses.lgpl3Plus;
        purpose = [
          "client"
          "server"
        ];
        src = fetchFromGitHub {
          owner = "isXander";
          repo = "Controlify";
          tag = "4.0.0";
          hash = "sha256-dNF57Y5JYXgxs7iVMtHSEiUg8S0MCakzhog4JlCkhPU=";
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
        postPatch = ''
          printf '26.3' > versions/current
          sed -i 's/val ciSingleBuild: String? = System.getenv("CI_SINGLE_BUILD")/val ciSingleBuild: String? = "26.3"/' settings.gradle.kts
          echo 'tasks.named("build") { dependsOn("stonecutterMergeAll") }' >> build.gradle.kts
          echo 'tasks.configureEach { if (!name.startsWith("stonecutter")) mustRunAfter("stonecutterMergeAll") }' >> build.gradle.kts
        '';
        postInstall = ''
          mkdir -p $out/share/java
          find versions/26.3/build/libs -maxdepth 1 \( -name '*-fabric.jar' -o -name '*-neoforge.jar' \) -exec cp {} $out/share/java/ \;
        '';
      };
in
{
  lockTarget = commonBuild;

  common = {
    license = lib.licenses.lgpl3Plus;
    purpose = [
      "client"
      "server"
    ];
  };

  versions."26.3" = {
    common.version = "4.0.0";

    loaders = {
      fabric.prebuilt = {
        src = "${commonBuild}/share/java/controlify-4.0.0+mc26.3-fabric.jar";
        name = "controlify-4.0.0+mc26.3-fabric.jar";
      };

      neoforge.prebuilt = {
        src = "${commonBuild}/share/java/controlify-4.0.0+mc26.3-neoforge.jar";
        name = "controlify-4.0.0+mc26.3-neoforge.jar";
      };
    };
  };
}
