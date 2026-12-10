{ fetchgit, lib }:

{
  common = {
    license = lib.licenses.mit;
    purpose = [ "client" ];
    fabricApiVersion = "0.166.2+26.3";
  };

  versions."26.3" = {
    common = {
      version = "3.11.11";
      src = fetchgit {
        url = "https://codeberg.org/LostLuma/Dynamic-FPS.git";
        rev = "f6412e2f652ed144899e8adbd2127ccf9f39a2e3"; # 3.11.11: stable/26.3.0 head
        hash = "sha256-FeRM7Ym6GGtJklqjLHXdsSQeT7//G+Rg40IJhItdbNU=";
      };
      gradleFlags = [
        "--no-configuration-cache"
        "-x"
        "test"
      ];
    };

    loaders = {
      fabric = {
        gradleInstallFlags = [ ":platforms:fabric:build" ];
        postPatch = ''
          sed -i '/include(":platforms:neoforge")/d' settings.gradle.kts
          sed -i 's/^fabric_api = ".*"/fabric_api = "0.166.2+26.3"/' gradle/libs.versions.toml
        '';
        postInstall = ''
          mkdir -p $out/share/java
          find platforms/fabric/build/libs -maxdepth 1 -name '*.jar' -not -name '*-sources.jar' -not -name '*-javadoc.jar' -not -name '*-raw.jar' -exec cp {} $out/share/java/ \;
        '';
      };

      neoforge = {
        withLoomCache = true;
        gradleInstallFlags = [ ":platforms:neoforge:build" ];
        postPatch = ''
          sed -i '/include(":platforms:fabric")/d' settings.gradle.kts
        '';
        postInstall = ''
          mkdir -p $out/share/java
          find platforms/neoforge/build/libs -maxdepth 1 -name '*.jar' -not -name '*-sources.jar' -not -name '*-javadoc.jar' -not -name '*-raw.jar' -exec cp {} $out/share/java/ \;
        '';
      };
    };
  };
}
