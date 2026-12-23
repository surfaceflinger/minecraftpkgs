{
  fetchFromGitHub,
  lib,
  replaceVars,
}:

{
  common = {
    license = lib.licenses.mit;
    purpose = [
      "client"
      "server"
    ];
  };

  versions."26.3" = {
    common = {
      version = "9.0.0";
      licenseFiles = [ "LICENSE" ];
      # Reproducibility: strip build timestamps written into MANIFEST.MF and jar entries.
      normalizeJars = true;
      src = fetchFromGitHub {
        owner = "malte0811";
        repo = "FerriteCore";
        tag = "build-9.0.0";
        hash = "sha256-G96FAcT5RSZd+e6UiU3hLtmwQj/RILvRbnuvyCqGWeg=";
      };
    };

    loaders = lib.genAttrs [ "fabric" "neoforge" ] (
      loader:
      let
        platform = if loader == "fabric" then "Fabric" else "NeoForge";
      in
      {
        withNeoFormCache = true;
        gradleInstallFlags = [ ":${platform}:assemble" ];
        patches = [
          (replaceVars ./patches/common.patch {
            inherit platform;
            mdgVersion = if loader == "fabric" then "2.0.141" else "2.0.147";
          })
        ];
        jarDir = "${platform}/build/libs";
      }
    );
  };
}
