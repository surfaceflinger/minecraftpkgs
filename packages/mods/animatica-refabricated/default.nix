{ fetchFromGitHub, lib }:

let
  stripOtherVersions = ''
    sed -i '/mc("26\.1"/d; /mc("26\.2"/d; /mc("26\.4"/d' settings.gradle.kts
  '';
  stonecutterInit = ''
    if [ -f stonecutter.gradle.kts ]; then
      for f in "$GRADLE_USER_HOME"/init.d/*-init.gradle; do
        sed -i 's/gradle.projectsLoaded {/gradle.projectsEvaluated {/' "$f"
      done
    fi
  '';
  switchInBuild = ''
    echo 'tasks.named("build") { dependsOn("stonecutterMerge") }' >> build.gradle.kts
    echo 'tasks.configureEach { if (!name.startsWith("stonecutter")) mustRunAfter("stonecutterMerge") }' >> build.gradle.kts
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
        postPatch = ''
          ${stripOtherVersions}
          sed -i 's/mc("26\.3", listOf("fabric", "neoforge"))/mc("26.3", listOf("fabric"))/' settings.gradle.kts
          sed -i 's/^deps\.fabric_api = .*/deps.fabric_api = 0.166.2+26.3/' versions/26.3-fabric/gradle.properties
          ${switchInBuild}
        '';
        postInstall = ''
          mkdir -p $out/share/java
          find versions/26.3-fabric/build/libs -maxdepth 1 -name '*.jar' -not -name '*-sources.jar' -not -name '*-javadoc.jar' -not -name '*-raw.jar' -exec cp {} $out/share/java/ \;
        '';
      };

      neoforge = {
        gradleInstallFlags = [ ":26.3-neoforge:build" ];
        postConfigureExtra = stonecutterInit;
        postPatch = ''
          ${stripOtherVersions}
          sed -i 's/mc("26\.3", listOf("fabric", "neoforge"))/mc("26.3", listOf("neoforge"))/' settings.gradle.kts
          sed -i 's/^stonecutter active .*/stonecutter active "26.3-neoforge"/' stonecutter.gradle.kts
          sed -i 's/vcsVersion = "26.3-fabric"/vcsVersion = "26.3-neoforge"/' settings.gradle.kts
          ${switchInBuild}
        '';
        postInstall = ''
          mkdir -p $out/share/java
          find versions/26.3-neoforge/build/libs -maxdepth 1 -name '*.jar' -not -name '*-sources.jar' -not -name '*-javadoc.jar' -not -name '*-raw.jar' -exec cp {} $out/share/java/ \;
        '';
      };
    };
  };
}
