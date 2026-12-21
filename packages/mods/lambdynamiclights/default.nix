{
  fetchFromGitHub,
  callPackage,
  buildGradlePackage,
  jdk25,
  gradleJdk21,
  gradleJdk25,
  gradle_9,
}:

let
  license = {
    fullName = "The Lambda License";
    shortName = "Lambda-License";
    url = "https://github.com/LambdAurora/LambDynamicLights/blob/v4.13.1+26.3/LICENSE";
    free = false;
  };

  commonBuild =
    callPackage ../../../builders/fabric/build.nix
      {
        inherit
          buildGradlePackage
          jdk25
          gradleJdk21
          gradleJdk25
          gradle_9
          ;
      }
      {
        pname = "lambdynamiclights";
        version = "4.13.1+26.3";
        inherit license;
        purpose = [ "client" ];
        src = fetchFromGitHub {
          owner = "LambdAurora";
          repo = "LambDynamicLights";
          tag = "v4.13.1+26.3";
          hash = "sha256-Vaz1OhSBGcJH/4flAk/rWiZMdPYazcyESRtqRSrRexw=";
        };
        lockFile = ./locks/fabric-26_3.lock;
        minecraftVersion = "26.3";
        fabricApiVersion = "0.166.2+26.3";
        gradleInstallFlags = [ "shadowJar" ];
        postPatch = ''
          sed -i 's/^fabric-api = ".*"/fabric-api = "0.166.2+26.3"/' gradle/libs.versions.toml
          sed -i '/version = (version as String) + "-local"/d' build_logic/src/main/kotlin/lambdynamiclights-common.gradle.kts
        '';
      };
in
{
  lockTarget = commonBuild;

  common = {
    inherit license;
    purpose = [ "client" ];
  };

  versions."26.3" = {
    common.version = "4.13.1+26.3";

    loaders = {
      fabric.prebuilt = {
        src = "${commonBuild}/share/java/lambdynamiclights-4.13.1+26.3.jar";
        name = "lambdynamiclights-4.13.1+26.3.jar";
      };

      neoforge.prebuilt = {
        src = "${commonBuild}/share/java/lambdynamiclights-4.13.1+26.3.jar";
        name = "lambdynamiclights-4.13.1+26.3.jar";
      };
    };
  };
}
