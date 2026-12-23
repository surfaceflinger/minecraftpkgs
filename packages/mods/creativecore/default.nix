{
  fetchFromGitHub,
  lib,
  runCommand,
}:

let
  creativeCoreSrc = fetchFromGitHub {
    owner = "CreativeMD";
    repo = "CreativeCore";
    rev = "380212c0ee7eb5138424b814094e1884e3baab5c"; # 2.14.25: pinned by FabricMods/ForgeMods 26.3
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
      cp -r ${creativeCoreSrc} $out/CreativeCore
    '';
in
{
  common = {
    license = lib.licenses.lgpl3Only;
    purpose = [
      "client"
      "server"
    ];
  };

  versions."26.3" = {
    common = {
      version = "2.14.25";
      jarDir = "CreativeCore/build/libs";
      gradleInstallFlags = [ ":CreativeCore:assemble" ];
      excludeJars = [ "*_SOURCE_*.jar" ];
    };

    loaders = {
      fabric = {
        src = mkCombinedSrc "creativecore-fabric-src" fabricRoot;
        postPatch = ''
          sed -i '/AmbientSounds\|EnhancedVisuals\|ItemPhysic\|OpticManager\|NoDurabilityLost\|SOLOnion/d' settings.gradle
          sed -i 's/^javaVersion=.*/javaVersion=25/' gradle.properties
        '';
      };

      neoforge = {
        src = mkCombinedSrc "creativecore-neoforge-src" forgeRoot;
        licenseFiles = [ "CreativeCore/LICENSE" ];
        # Reproducibility: ForgeMods' NeoForge jar plugin embeds build timestamps.
        normalizeJars = true;
        gradleFlags = [ "--no-configuration-cache" ];
        postPatch = ''
          sed -i '/AmbientSounds\|CMDCam\|EnhancedVisuals\|Friendermite\|ItemPhysic\|OpticManager\|PlayerRevive\|Spice-of-Life\|NoDurabilityLost/d' settings.gradle
          touch buildSrc/build.gradle
        '';
      };
    };
  };
}
