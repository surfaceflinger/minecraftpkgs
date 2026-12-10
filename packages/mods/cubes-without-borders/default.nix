{
  fetchFromGitHub,
  lib,
  callPackage,
  buildGradlePackage,
  jdk25,
  gradleJdk21,
  gradleJdk25,
  gradle_9,
}:

let
  source = {
    pname = "cubes-without-borders";
    version = "5.0.0";
    license = lib.licenses.mit;
    purpose = [ "client" ];
    src = fetchFromGitHub {
      owner = "Kira-NT";
      repo = "cubes-without-borders";
      tag = "v5.0.0";
      hash = "sha256-uVIba+McRYzVSooUv8u9KA085Oo+Rc3XilnGG4Bhge0=";
    };
    lockFile = ./locks/fabric-26_3.lock;
    minecraftVersion = "26.3";
    gradleInstallFlags = [ ":26.3:build" ];
    postConfigureExtra = ''
      for f in "$GRADLE_USER_HOME"/init.d/*-init.gradle; do
        sed -i '/^gradle\.projectsLoaded {/,/^}/d' "$f"
      done
    '';
    postPatch = ''
      awk '/^\[/ { keep = ($0 !~ /^\["/ || $0 ~ /^\["26\.3"/) } keep { print }' stonecutter.properties.toml > stonecutter.tmp
      mv stonecutter.tmp stonecutter.properties.toml
      sed -i 's/val isRelease = .*/val isRelease = true/' build.gradle.kts
      sed -i '/vendor = JvmVendorSpec.ADOPTIUM/d' build.gradle.kts
      echo 'tasks.withType<org.gradle.api.tasks.bundling.Jar>().configureEach {' >> build.gradle.kts
      echo '    isPreserveFileTimestamps = false' >> build.gradle.kts
      echo '    isReproducibleFileOrder = true' >> build.gradle.kts
      echo '}' >> build.gradle.kts
    '';
    postInstall = ''
      mkdir -p $out/share/java
      find versions/26.3/build/libs -maxdepth 1 -name '*.jar' \
        -not -name '*-sources.jar' -not -name '*-javadoc.jar' \
        -not -name '*-dev.jar' -not -name '*-shadow.jar' \
        -exec cp {} $out/share/java/ \;
    '';
  };

  commonBuild = callPackage ../../../builders/fabric/build.nix {
    inherit
      buildGradlePackage
      jdk25
      gradleJdk21
      gradleJdk25
      gradle_9
      ;
  } source;
in
{
  lockTarget = commonBuild;

  common = {
    license = lib.licenses.mit;
    purpose = [ "client" ];
  };

  versions."26.3" = {
    common.version = "5.0.0";

    loaders = {
      fabric.prebuilt = {
        src = "${commonBuild}/share/java/cwb-5.0.0+26.3.jar";
        name = "cwb-5.0.0+26.3.jar";
      };

      neoforge.prebuilt = {
        src = "${commonBuild}/share/java/cwb-5.0.0+26.3.jar";
        name = "cwb-5.0.0+26.3.jar";
      };
    };
  };
}
