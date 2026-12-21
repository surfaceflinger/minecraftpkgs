{
  buildGradlePackage,
  callPackage,
  fetchFromGitHub,
  gradle_8,
  gradleJdk21,
  gradleJdk25,
  jdk8,
  lib,
  runCommand,
}:

let
  gradleJdk8 = callPackage ../../devel/gradle-jdk {
    jdk = jdk8;
    javaVersion = "1.8.0";
  };

  commonConfigSrc = fetchFromGitHub {
    owner = "KostromDan";
    repo = "Crash-Assistant";
    rev = "ac17774c09d606c40a845e287162a2701937c168"; # app-common-config head for 1.11.14
    hash = "sha256-81w5AgXeE17p2n4ooxvutsGolWHhktgcVrzOcSzoycA=";
  };

  commonConfig = buildGradlePackage {
    pname = "crash-assistant-common-config";
    version = "1.11.14";
    src = commonConfigSrc;
    lockFile = ./locks/app-common-config.lock;
    gradle = gradle_8;
    buildJdk = gradleJdk21;
    gradleFlags = [
      "--offline"
      "-Porg.gradle.java.installations.paths=${gradleJdk8},${gradleJdk21}"
      "-Porg.gradle.java.installations.auto-detect=false"
    ];
    gradleInstallFlags = [ ":jar_generation:common_config_1_18_2__upper:shadowJar" ];
    postPatch = ''
      rm -f gradle/gradle-daemon-jvm.properties
      sed -i '/app_legacy\|common_config_1_7_10\|common_config_1_8__1_16_5\|common_config_1_17__1_18_1/d' settings.gradle
      sed -i 's/JavaLanguageVersion\.of(9)/JavaLanguageVersion.of(21)/; /targetCompatibility = JavaVersion\.VERSION_1_9/a\    options.release = 9' app/build.gradle
      sed -i "s/dependsOn(':common_config:build')/dependsOn(':common_config:assemble')/" app/build.gradle
    '';
    postInstall = ''
      mkdir -p $out
      cp jar_generation/common_config_1_18_2__upper/build/libs/common_config_1_18_2__upper.jar $out/
      cp changelog.md $out/
    '';
  };

  modSrc = fetchFromGitHub {
    owner = "KostromDan";
    repo = "Crash-Assistant";
    rev = "dd39ca5c8d2d292cc2c0f8c89123b7df1e3ffc4b"; # 1.11.14: 26.2 branch head
    hash = "sha256-XuVfpDgV6kqsKamDWaEGx+6q/64pER0++enoVn7eixQ=";
  };

  combinedSrc = runCommand "crash-assistant-src" { } ''
    cp -r ${modSrc} $out
    chmod -R u+w $out
    mkdir -p $out/app_common-config_libs
    cp ${commonConfig}/common_config_1_18_2__upper.jar ${commonConfig}/changelog.md $out/app_common-config_libs/
  '';
in
{
  common = {
    license = lib.licenses.unfree // {
      fullName = "KostromDan's Modded Minecraft License 1.1.3";
      url = "https://github.com/KostromDan/Crash-Assistant/blob/26.2/LICENSE.md";
    };
    purpose = [ "client" ];
  };

  versions."26.3" = {
    common = {
      version = "1.11.14";
      src = combinedSrc;
      buildMinecraftVersion = "26.2";
    };

    loaders = {
      fabric = {
        buildJdk = gradleJdk25;
        gradleFlags = [
          "-Porg.gradle.java.installations.paths=${gradleJdk25}"
          "-Porg.gradle.java.installations.auto-detect=false"
        ];
        gradleInstallFlags = [ ":fabric:jar" ];
        postPatch = ''
          sed -i "/include 'neoforge'/d; /include 'neoforge_coremod'/d; /include 'forge'/d; /include 'forge_coremod'/d" settings.gradle
          sed -i '/net\.minecraftforge\.gradle/d; /net\.neoforged\.moddev/d' build.gradle
          sed -i 's/^loom_version=.*/loom_version=1.19-SNAPSHOT/' gradle.properties
        '';
        postInstall = ''
          mkdir -p $out/share/java
          find fabric/build/libs -maxdepth 1 -name '*.jar' -not -name '*-sources.jar' -not -name '*-javadoc.jar' -not -name '*-raw.jar' -exec cp {} $out/share/java/ \;
        '';
      };

      neoforge = {
        withLoomCache = true;
        gradleInstallFlags = [ ":neoforge_coremod:jar" ];
        postPatch = ''
          sed -i "/include 'fabric'/d; /include 'forge'/d; /include 'forge_coremod'/d" settings.gradle
          sed -i '/net\.minecraftforge\.gradle/d' build.gradle
          sed -i 's/^loom_version=.*/loom_version=1.19-SNAPSHOT/' gradle.properties
          sed -i "s/compileOnly project(':common')\.sourceSets\.main\.output/compileOnly project.project(':common').sourceSets.main.output/" neoforge/build.gradle
          sed -i "s/compileOnly project(':neoforge')\.sourceSets\.main\.output/compileOnly project.project(':neoforge').sourceSets.main.output/" neoforge_coremod/build.gradle
        '';
        postInstall = ''
          mkdir -p $out/share/java
          find neoforge_coremod/build/libs -maxdepth 1 -name '*.jar' -not -name '*-sources.jar' -not -name '*-javadoc.jar' -not -name '*-raw.jar' -exec cp {} $out/share/java/ \;
        '';
      };
    };
  };
}
