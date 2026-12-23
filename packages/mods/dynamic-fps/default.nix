{
  fabricAndNeoForge,
  fetchgit,
  lib,
}:

{
  common = {
    license = lib.licenses.mit;
    purpose = [ "client" ];
  };

  versions."26.3" = {
    common = {
      version = "3.11.11";
      licenseFiles = [ "LICENSE" ];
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

    loaders = fabricAndNeoForge (
      loader: other: {
        withLoomCache = true;
        gradleInstallFlags = [ ":platforms:${loader}:build" ];
        postPatch = ''
          sed -i '/include(":platforms:${other}")/d' settings.gradle.kts
        ''
        + lib.optionalString (loader == "fabric") ''
          sed -i 's/^fabric_api = ".*"/fabric_api = "0.166.2+26.3"/' gradle/libs.versions.toml
        '';
        jarDir = "platforms/${loader}/build/libs";
      }
    );
  };
}
