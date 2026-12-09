{ fetchFromGitHub, gradle_9_7 }:

{
  common = {
    license = {
      fullName = "Don't Be a Jerk";
      shortName = "Dont-Be-a-Jerk";
      url = "https://github.com/way2muchnoise/BetterAdvancements/blob/master/LICENSE.md";
      free = false;
    };
    purpose = [ "client" ];
    fabricApiVersion = "0.166.2+26.3";
  };

  versions."26.3" = {
    common = {
      version = "0.6.0.81";
      src = fetchFromGitHub {
        owner = "way2muchnoise";
        repo = "BetterAdvancements";
        rev = "aeb99d07e624336c62559a0555b45d1d64d41d2c"; # 0.6.0.81: master head
        hash = "sha256-MbkyV6Z2NqyXGLdoZsem+zgGY3fEcgljax2ouR5xAkc=";
      };
    };

    loaders = {
      fabric = {
        gradle = gradle_9_7;
        gradleInstallFlags = [ ":Fabric:shadowJar" ];
        postPatch = ''
          sed -i '/"ForgeApi", "Forge"/d; /"NeoForgeApi", "NeoForge"/d' settings.gradle.kts
          sed -i 's/buildNumber = "local"/buildNumber = "81"/' build.gradle.kts
          sed -i 's/^fabricVersion=.*/fabricVersion=0.166.2+26.3/' gradle.properties
        '';
        postInstall = ''
          mkdir -p $out/share/java
          find output -maxdepth 1 -name 'BetterAdvancements-Fabric-*.jar' -exec cp {} $out/share/java/ \;
        '';
      };

      neoforge = {
        withLoomCache = true;
        gradle = gradle_9_7;
        gradleInstallFlags = [ ":NeoForge:shadowJar" ];
        postPatch = ''
          sed -i '/"ForgeApi", "Forge"/d; /"FabricApi", "Fabric"/d' settings.gradle.kts
          sed -i 's/buildNumber = "local"/buildNumber = "81"/' build.gradle.kts
          sed -i 's/^fabricVersion=.*/fabricVersion=0.166.2+26.3/' gradle.properties
        '';
        postInstall = ''
          mkdir -p $out/share/java
          find output -maxdepth 1 -name 'BetterAdvancements-NeoForge-*.jar' -exec cp {} $out/share/java/ \;
        '';
      };
    };
  };
}
