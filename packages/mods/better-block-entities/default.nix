{ fetchFromGitHub, lib }:

{
  common = {
    license = lib.licenses.lgpl3Plus;
    purpose = [ "client" ];
    fabricApiVersion = "0.166.2+26.3";
  };

  versions."26.3" = {
    common = {
      version = "1.4.1+mc26.3";
      src = fetchFromGitHub {
        owner = "ceeden";
        repo = "betterblockentities";
        tag = "mc26.3-1.4.1";
        hash = "sha256-RBOH2Z0kIBHfrUtKldEyiT+3vnVs9dU8hdTcQfg7JKc=";
      };
    };

    loaders = {
      fabric = {
        gradleFlags = [ "-Pbuild.release" ];
        gradleInstallFlags = [ ":fabric:build" ];
        postPatch = ''
          sed -i '/include("neoforge")/d' settings.gradle.kts
          sed -i 's/0.160.5+26.3/0.166.2+26.3/' buildSrc/src/main/kotlin/BuildConfig.kt
        '';
        postInstall = ''
          mkdir -p $out/share/java
          find build/mod -maxdepth 1 -name '*.jar' -exec cp {} $out/share/java/ \;
        '';
      };

      neoforge = {
        withLoomCache = true;
        gradleFlags = [ "-Pbuild.release" ];
        gradleInstallFlags = [ ":neoforge:build" ];
        postPatch = ''
          sed -i '/include("fabric")/d' settings.gradle.kts
          sed -i 's/0.160.5+26.3/0.166.2+26.3/' buildSrc/src/main/kotlin/BuildConfig.kt
        '';
        postInstall = ''
          mkdir -p $out/share/java
          find build/mod -maxdepth 1 -name '*.jar' -exec cp {} $out/share/java/ \;
        '';
      };
    };
  };
}
