{ fetchFromGitHub, lib }:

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
      version = "3.9.7+26.3";
      src = fetchFromGitHub {
        owner = "isXander";
        repo = "YetAnotherConfigLib";
        rev = "97f89e5bd0eff3811324680b6dec9e0e1009b8c0"; # 3.9.7: post-release keybind fix
        hash = "sha256-+o3olmc2E8uM7gum/rKO1HorzUsvPL0NRuKgBoFOMI8=";
      };
    };

    loaders = {
      fabric = {
        gradleInstallFlags = [ ":26.3-fabric:assemble" ];
        postPatch = ''
          sed -i '/mc("26\.1"/d; /mc("26\.2"/d; s/listOf("fabric", "neoforge")/listOf("fabric")/' settings.gradle.kts
          sed -i 's/val snapshotVer = .*/val snapshotVer = "local"/; /grgit/d' build.gradle.kts
        '';
        postInstall = ''
          mkdir -p $out/share/java
          find versions/26.3-fabric/build/libs -maxdepth 1 -name '*.jar' -not -name '*-sources.jar' -not -name '*-javadoc.jar' -not -name '*-raw.jar' -exec cp {} $out/share/java/ \;
        '';
      };

      neoforge = {
        gradleInstallFlags = [ ":26.3-neoforge:assemble" ];
        postPatch = ''
          patch -p1 < ${./patches/neoforge-26_3.patch}
          sed -i '/mc("26\.1"/d; /mc("26\.2"/d; s/listOf("fabric", "neoforge")/listOf("neoforge")/' settings.gradle.kts
          sed -i 's/val snapshotVer = .*/val snapshotVer = "local"/; /grgit/d' build.gradle.kts
        '';
        postInstall = ''
          mkdir -p $out/share/java
          find versions/26.3-neoforge/build/libs -maxdepth 1 -name '*.jar' -not -name '*-sources.jar' -not -name '*-javadoc.jar' -not -name '*-raw.jar' -exec cp {} $out/share/java/ \;
        '';
      };
    };
  };
}
