{ fetchFromGitHub, lib }:

let
  greenlightSrc = fetchFromGitHub {
    owner = "FlashyReese";
    repo = "greenlight";
    tag = "mc26.3-0.1.0";
    hash = "sha256-Rhy9yA28PeYcc/DtAzQI3ArahG18DgMPXkpid7LQmAU=";
  };

  patchGreenlight = ''
    mkdir -p greenlight-api/src
    cp -r ${greenlightSrc}/api/src/main greenlight-api/src/main
    chmod -R u+w greenlight-api
    cat > greenlight-api/build.gradle.kts <<'EOF'
    plugins {
        id("java-library")
        id("dev.architectury.loom-no-remap")
    }
    group = "me.flashyreese.mods"
    version = rootProject.extra["GREENLIGHT_VERSION"] as String
    base.archivesName = "greenlight-api"
    dependencies {
        minecraft("net.minecraft:minecraft:${"$"}{rootProject.extra["MINECRAFT_VERSION"]}")
    }
    EOF
    echo 'include("greenlight-api")' >> settings.gradle.kts
    sed -i '/maven("https:\/\/maven\.flashyreese\.me\//d' build.gradle.kts
    sed -i 's/"me\.flashyreese\.mods:greenlight-api:\$GREENLIGHT_VERSION"/project(":greenlight-api")/g' \
      common/build.gradle.kts fabric/build.gradle.kts neoforge/build.gradle.kts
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
      version = "0.9.7+26.3";
      src = fetchFromGitHub {
        owner = "FlashyReese";
        repo = "sodium-extra-fabric";
        tag = "mc26.3-0.9.7";
        hash = "sha256-MFdmSo3G802oMXjvXFTcSlUOnYBm0mx7TQbhd8XUKHQ=";
      };
      gradleFlags = [ "-Pbuild.release=true" ];
      excludeJars = [ "*-dev.jar" ];
    };

    loaders = {
      fabric = {
        gradleInstallFlags = [ ":fabric:shadowJar" ];
        postPatch = ''
          sed -i '/^include("neoforge")$/d' settings.gradle.kts
        ''
        + patchGreenlight;
        jarDir = "fabric/build/libs";
      };

      neoforge = {
        withLoomCache = true;
        gradleInstallFlags = [ ":neoforge:shadowJar" ];
        postPatch = ''
          sed -i '/^include("fabric")$/d' settings.gradle.kts
        ''
        + patchGreenlight;
        jarDir = "neoforge/build/libs";
      };
    };
  };
}
