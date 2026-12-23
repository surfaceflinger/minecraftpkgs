{
  callPackage,
  fetchFromGitHub,
  lib,
}:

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
      licenseFiles = [ "LICENSE" ];
      postInstall = ''
        mkdir -p $out/share/java
        cp build/libs/*-all.jar $out/share/java/
      '';
    };

    loaders = {
      fabric = {
        version = "0.3.0-alpha.0.7+26.3";
        src = fetchFromGitHub {
          owner = "RelativityMC";
          repo = "ScalableLux";
          rev = "066a8cbeee56c5a164e5406c7518b9486e466cfa"; # 0.3.0-alpha.0.7: untagged release commit
          hash = "sha256-Xyo+G7CrFNj2/7FJpVU+FIfICSYrtjBvKTSiwbSXG1I=";
          fetchSubmodules = true;
        };
        postPatch = ''
          sed -i 's/version = project\.mod_version + "\." + getVersionSuffix()/version = project.mod_version + ".7"/' build.gradle
        '';
      };

      neoforge = {
        version = "0.3.0-alpha.0.17+26.3";
        src = fetchFromGitHub {
          owner = "RelativityMC";
          repo = "ScalableLux";
          rev = "79512f5712d749496e83059314a186d310cffaf0"; # 0.3.0-alpha.0.17: port/neoforge/26.3.0 head
          hash = "sha256-7CEb8jEqBgHxIAiw9j/z+EXZRLmZ5+fnm+VEQ9EAW5M=";
          fetchSubmodules = true;
        };
        withLoomCache = true;
        overrides = callPackage ./nfrt-overrides.nix { };
        postPatch = ''
          patch -p1 -d ScalableLux < patches/main/0001-Buildscript-setup.patch
          patch -p1 -d ScalableLux < patches/main/0002-Port-to-NeoForge.patch
          find ScalableLux -mindepth 1 -maxdepth 1 ! -name FlowSched -exec cp -r -t . {} +
          sed -i "s|includeBuild('../FlowSched')|includeBuild('FlowSched')|" settings.gradle
          sed -i 's/^forge_version=.*/forge_version=26.3.0.119/' gradle.properties
          sed -i 's/version = project\.mod_version + "\." + getVersionSuffix()/version = project.mod_version + ".17"/' build.gradle
        '';
      };
    };
  };
}
