{
  fetchFromGitHub,
  git,
  gradleJdk25,
  lib,
  runCommand,
}:

let
  entityCullingSrc = fetchFromGitHub {
    owner = "tr7zw";
    repo = "EntityCulling";
    rev = "9d0d4c13f7df21eaab01fa694b9a5fc9b72f8f73"; # 1.12.3: main head with 26.3 support
    hash = "sha256-lIUvRNx48H6YN7cOgqm0R3rXbiOo8za5xsh1Xyorn/Q=";
  };

  processedModTemplate = fetchFromGitHub {
    owner = "tr7zw";
    repo = "ProcessedModTemplate";
    rev = "9a78094f4dc7070d177593471a24273ab59261d7"; # master head matching EntityCulling
    hash = "sha256-fLCVPKoKCM8tu4PQhN18/z73p6E7gJLgieQEK4di4Bw=";
  };

  composedSrc =
    runCommand "entityculling-composed-src"
      {
        nativeBuildInputs = [
          git
          gradleJdk25
        ];
      }
      ''
        cp -r ${entityCullingSrc} $out
        chmod -R u+w $out
        cd $out
        ln -s ${processedModTemplate} .template
        sed -i 's|source: .*|source: ".template"|' gradle-compose.yml
        git init -q
        git add gradlecw
        java -jar gradle/gradle-compose.jar
        rm -rf .git .template
      '';

  mkPostPatch = target: ''
    touch skipLegacy
    printf '{\n  "versions": [\n    "%s"\n  ]\n}\n' '${target}' > modern.json
    printf '%s' '${target}' > versions/mainProject
    sed -i '/com\.diffplug\.spotless/d; /org\.ajoberstar\.grgit/d; /import org\.ajoberstar\.grgit\.Grgit/d; /gradle\.beforeProject/,/^}/d' settings.gradle
    sed -i '/spotless/d' commonLoom.gradle commonNeoGradle.gradle
    printf '\ngradle.beforeProject { if (it == gradle.rootProject) gradle.ext.versionMetadata = "" }\n' >> settings.gradle
  '';
in
{
  common = {
    license = lib.licenses.unfree // {
      fullName = "tr7zw Protective License";
      url = "https://github.com/tr7zw/EntityCulling/blob/main/LICENSE-EntityCulling";
    };
    purpose = [ "client" ];
  };

  versions."26.3" = {
    common = {
      version = "1.12.3";
      src = composedSrc;
      withStonecutter = true;
      gradleFlags = [ "-Pbuild.release=true" ];
      excludeJars = [ "*-all.jar" ];
    };

    loaders = {
      fabric = {
        gradleInstallFlags = [ ":26.3-fabric:jar" ];
        patches = [ ./patches/common.patch ];
        postPatch = mkPostPatch "26.3-fabric";
        jarDir = "versions/26.3-fabric/build/libs";
      };

      neoforge = {
        gradleInstallFlags = [ ":26.3-neoforge:jar" ];
        patches = [
          ./patches/common.patch
          ./patches/neoforge.patch
        ];
        postPatch = mkPostPatch "26.3-neoforge" + ''
          sed -i 's/^minecraft_dependency=~26\.3$/minecraft_dependency=[26.3,26.4)/' versions/26.3-neoforge/gradle.properties
        '';
        jarDir = "versions/26.3-neoforge/build/libs";
      };
    };
  };
}
