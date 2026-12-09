{ fetchFromGitHub, lib }:

let
  toolchainInit = builtins.toFile "toolchain.gradle" ''
    gradle.projectsEvaluated {
        allprojects { p ->
            def javaExt = p.extensions.findByName('java')
            if (javaExt != null) {
                javaExt.toolchain.vendor.set(org.gradle.jvm.toolchain.JvmVendorSpec.matching('N/A'))
            }
        }
    }
  '';
in
{
  common = {
    license = lib.licenses.mpl20;
    purpose = [
      "client"
      "server"
    ];
    fabricApiVersion = "0.166.2+26.3";
  };

  versions."26.3" = {
    common = {
      version = "26.3.1";
      src = fetchFromGitHub {
        owner = "Fuzss";
        repo = "forgeconfigapiport";
        rev = "v26.3.1-mc26.3.x";
        hash = "sha256-TYiegCSwj6ZVBh1lP+jLGIuyCUpC4gAc60JyP5COqDI=";
      };
    };

    loaders = {
      fabric = {
        withNeoFormCache = true;
        gradleFlags = [
          "-I"
          "toolchain.gradle"
        ];
        gradleInstallFlags = [ ":Fabric:assemble" ];
        postPatch = ''
          cp ${toolchainInit} toolchain.gradle
          sed -i 's|id("fuzs.multiloader.multiloader-convention-plugins-settings")$|id("fuzs.multiloader.multiloader-convention-plugins-settings") version "1.1-SNAPSHOT"|' settings.gradle.kts
          sed -i 's/^project\.platforms=.*/project.platforms=Common, Common-ForgeApi, Common-NeoForgeApi, Fabric/' gradle.properties
          cat >> settings.gradle.kts <<'EOF'
          gradle.beforeProject {
              repositories.configureEach {
                  if (this is org.gradle.api.artifacts.repositories.MavenArtifactRepository && url.host == "maven.wispforest.io") {
                      content { excludeGroupByRegex(".*") }
                  }
              }
          }
          EOF
        '';
        postInstall = ''
          mkdir -p $out/share/java
          find Fabric/build/libs -maxdepth 1 -name '*.jar' -not -name '*-sources.jar' -not -name '*-javadoc.jar' -not -name '*-raw.jar' -exec cp {} $out/share/java/ \;
        '';
      };

      neoforge = {
        gradleFlags = [
          "-I"
          "toolchain.gradle"
        ];
        gradleInstallFlags = [ ":NeoForge:assemble" ];
        # 26.3-v5 matches the 26.3.1 release; later catalogs moved past FML's SERVER enum.
        postPatch = ''
          cp ${toolchainInit} toolchain.gradle
          sed -i 's/^project\.libs=.*/project.libs=26.3-v5/' gradle.properties
          sed -i 's|id("fuzs.multiloader.multiloader-convention-plugins-settings")$|id("fuzs.multiloader.multiloader-convention-plugins-settings") version "1.1-SNAPSHOT"|' settings.gradle.kts
          sed -i 's/^project\.platforms=.*/project.platforms=Common, Common-ForgeApi, Common-NeoForgeApi, NeoForge/' gradle.properties
          cat >> settings.gradle.kts <<'EOF'
          gradle.beforeProject {
              repositories.configureEach {
                  if (this is org.gradle.api.artifacts.repositories.MavenArtifactRepository && url.host == "maven.wispforest.io") {
                      content { excludeGroupByRegex(".*") }
                  }
              }
          }
          EOF
        '';
        postInstall = ''
          mkdir -p $out/share/java
          find NeoForge/build/libs -maxdepth 1 -name '*.jar' -not -name '*-sources.jar' -not -name '*-javadoc.jar' -not -name '*-raw.jar' -exec cp {} $out/share/java/ \;
        '';
      };
    };
  };
}
