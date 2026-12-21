{
  fetchFromGitHub,
  lib,
  runCommand,
  gradleJdk25,
}:

let
  ambientSoundsSrc = fetchFromGitHub {
    owner = "CreativeMD";
    repo = "AmbientSounds";
    rev = "e4c8c2df10b51733652b5ac612fb9bd2f72c2326"; # 6.3.11: pinned by FabricMods/ForgeMods 26.3
    hash = "sha256-v6yNjQvarZB3BQ9OnQ+cnLR2rMwpN1cMDhtwmVl+8cc=";
  };

  creativeCoreSrc = fetchFromGitHub {
    owner = "CreativeMD";
    repo = "CreativeCore";
    rev = "380212c0ee7eb5138424b814094e1884e3baab5c"; # 2.14.14: pinned by FabricMods/ForgeMods 26.3
    hash = "sha256-jNgGLuXA0+OQdR7Mb4ha5VO29Mhaxb5BDbZ3jNGkSis=";
  };

  fabricRoot = fetchFromGitHub {
    owner = "CreativeMD";
    repo = "FabricMods";
    rev = "ba12f706ba462eb75017060e4a9050487846e444"; # 26.3 parent harness before 26.4 port
    hash = "sha256-G/7FOlGR0FLhfS7aJkkU/eXwADAqkgOm1C2RsPnyr98=";
  };

  forgeRoot = fetchFromGitHub {
    owner = "CreativeMD";
    repo = "ForgeMods";
    rev = "45aee1e791916b4c476eba7a10e5d18d71c9e75f"; # 26.3 parent harness before 26.4 port
    hash = "sha256-VYtDrwSq0+IptCZSOk8K1O6NF6kh2V8U0iviAf7zDUE=";
  };

  mkCombinedSrc =
    name: root:
    runCommand name { } ''
      cp -r ${root} $out
      chmod -R u+w $out
      rm -rf $out/AmbientSounds $out/CreativeCore
      cp -r ${ambientSoundsSrc} $out/AmbientSounds
      cp -r ${creativeCoreSrc} $out/CreativeCore
    '';
in
{
  common = {
    license = lib.licenses.lgpl3Only;
    purpose = [ "client" ];
  };

  versions."26.3" = {
    common.version = "6.3.11";

    loaders = {
      fabric = {
        src = mkCombinedSrc "ambientsounds-fabric-src" fabricRoot;
        buildJdk = gradleJdk25;
        gradleFlags = [
          "-Porg.gradle.java.installations.paths=${gradleJdk25}"
          "-Porg.gradle.java.installations.auto-detect=false"
        ];
        gradleInstallFlags = [ ":AmbientSounds:assemble" ];
        postPatch = ''
          sed -i '/EnhancedVisuals\|ItemPhysic\|OpticManager\|NoDurabilityLost\|SOLOnion/d' settings.gradle
          sed -i 's/^javaVersion=.*/javaVersion=25/' gradle.properties
        '';
        postInstall = ''
          mkdir -p $out/share/java
          find AmbientSounds/build/libs -maxdepth 1 -name '*.jar' -not -name '*-sources.jar' -not -name '*_SOURCE_*.jar' -not -name '*-javadoc.jar' -not -name '*-raw.jar' -exec cp {} $out/share/java/ \;
        '';
      };

      neoforge = {
        src = mkCombinedSrc "ambientsounds-neoforge-src" forgeRoot;
        gradleFlags = [ "--no-configuration-cache" ];
        gradleInstallFlags = [ ":AmbientSounds:assemble" ];
        postPatch = ''
          sed -i '/CMDCam\|EnhancedVisuals\|Friendermite\|ItemPhysic\|OpticManager\|PlayerRevive\|Spice-of-Life\|NoDurabilityLost/d' settings.gradle
          touch buildSrc/build.gradle
        '';
        postInstall = ''
          mkdir -p $out/share/java
          find AmbientSounds/build/libs -maxdepth 1 -name '*.jar' -not -name '*-sources.jar' -not -name '*_SOURCE_*.jar' -not -name '*-javadoc.jar' -not -name '*-raw.jar' -exec cp {} $out/share/java/ \;
        '';
      };
    };
  };
}
