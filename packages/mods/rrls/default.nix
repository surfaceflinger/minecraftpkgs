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
        pname = "rrls";
        version = "5.3.0+mc26.3";
        license = lib.licenses.osl3;
        purpose = [ "client" ];
        src = fetchFromGitHub {
          owner = "dima-dencep";
          repo = "rrls";
          tag = "26.3-5.3.0";
          hash = "sha256-8z/OkuXq5kssDlArMzzhy5fkPxWQW5RjHpSmdqsIDEE=";
        };
        lockFile = ./locks/fabric-26_3.lock;
        minecraftVersion = "26.3";
        fabricApiVersion = "0.166.2+26.3";
        gradleInstallFlags = [ "assemble" ];
        postConfigureExtra = ''
          mkdir -p "$GRADLE_USER_HOME/caches/unimined/net/minecraft/minecraft/26.3"
          mkdir -p "$GRADLE_USER_HOME/caches/unimined/net/fabricmc/fabric-api/fabric-api/0.166.2+26.3"
          cp "$loomDependencies/mojang_versions_manifest.json" "$GRADLE_USER_HOME/caches/unimined/manifest.json"
          cp "$loomDependencies/26.3/mojang_minecraft_info.json" "$GRADLE_USER_HOME/caches/unimined/net/minecraft/minecraft/26.3/version.json"
          cp "$loomDependencies/26.3/minecraft-client.jar" "$GRADLE_USER_HOME/caches/unimined/net/minecraft/minecraft/26.3/minecraft-26.3-client.jar"
          cp "$loomDependencies/26.3/minecraft-server.jar" "$GRADLE_USER_HOME/caches/unimined/net/minecraft/minecraft/26.3/minecraft-26.3-server.jar"
          cp "$loomDependencies/fabric-api/fabric-api-0.166.2+26.3.pom" "$GRADLE_USER_HOME/caches/unimined/net/fabricmc/fabric-api/fabric-api/0.166.2+26.3/fabric-api-0.166.2+26.3.pom"
          chmod -R u+w "$GRADLE_USER_HOME/caches/unimined"
        '';
        postInstall = ''
          mkdir -p $out/share/java
          cp build/libs/rrls-5.3.0+mc.26.3.jar $out/share/java/
        '';
      };
in
{
  lockTarget = commonBuild;

  common = {
    license = lib.licenses.osl3;
    purpose = [ "client" ];
  };

  versions."26.3" = {
    common.version = "5.3.0+mc26.3";

    loaders = {
      fabric.prebuilt = {
        src = "${commonBuild}/share/java/rrls-5.3.0+mc.26.3.jar";
        name = "rrls-5.3.0+mc.26.3.jar";
      };

      neoforge.prebuilt = {
        src = "${commonBuild}/share/java/rrls-5.3.0+mc.26.3.jar";
        name = "rrls-5.3.0+mc.26.3.jar";
      };
    };
  };
}
