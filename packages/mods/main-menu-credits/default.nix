{
  fetchFromGitHub,
  lib,
  callPackage,
  buildGradlePackage,
  gradleJdk21,
  gradleJdk25,
  gradle_9,
}:

let
  commonBuild =
    callPackage ../../../builders/neoforge/build.nix
      {
        inherit
          buildGradlePackage
          gradleJdk21
          gradleJdk25
          gradle_9
          ;
      }
      {
        pname = "main-menu-credits";
        version = "1.4.0+26.2";
        license = lib.licenses.mpl20;
        purpose = [ "client" ];
        src = fetchFromGitHub {
          owner = "isXander";
          repo = "main-menu-credits";
          rev = "37001ecab1a68955f02c74cc51a7aa6367aa4763"; # 1.4.0+26.2: last 26.2 commit before 26.4 port
          hash = "sha256-x0VtaNIAHUp10jFjdaWqElpvExUIAXQ2bPYpbt4XcCo=";
        };
        lockFile = ./locks/neoforge-26_3.lock;
        minecraftVersion = "26.2";
        withLoomCache = true;
        withNeoGradleCache = true;
        gradleFlags = [ "--no-configuration-cache" ];
        gradleInstallFlags = [ "universalJar" ];
        postInstall = ''
          mkdir -p $out/share/java
          cp build/libs/main-menu-credits-1.4.0+26.2-universal.jar $out/share/java/
        '';
      };
in
{
  lockTarget = commonBuild;

  common = {
    license = lib.licenses.mpl20;
    purpose = [ "client" ];
  };

  versions."26.3" = {
    common.version = "1.4.0+26.2";

    loaders = {
      fabric.prebuilt = {
        src = "${commonBuild}/share/java/main-menu-credits-1.4.0+26.2-universal.jar";
        name = "main-menu-credits-1.4.0+26.2-universal.jar";
      };

      neoforge.prebuilt = {
        src = "${commonBuild}/share/java/main-menu-credits-1.4.0+26.2-universal.jar";
        name = "main-menu-credits-1.4.0+26.2-universal.jar";
      };
    };
  };
}
