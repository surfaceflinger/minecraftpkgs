{
  fabricAndNeoForge,
  fetchFromGitHub,
  lib,
}:

{
  common = {
    license = lib.licenses.lgpl3Plus;
    purpose = [ "client" ];
  };

  versions."26.3" = {
    common = {
      version = "1.17.2+26.3";
      src = fetchFromGitHub {
        owner = "RaphiMC";
        repo = "ImmediatelyFast";
        tag = "v1.17.2";
        hash = "sha256-lKO3LIIPzqCFzugDHWtK3pnl4RaVXibWvu3z82EPtIg=";
      };
    };

    loaders = fabricAndNeoForge (
      loader: other: {
        withLoomCache = true;
        gradleInstallFlags = [ ":${loader}:assemble" ];
        postPatch = ''
          sed -i '/^include(":${other}")$/d' settings.gradle
        '';
        jarDir = "${loader}/build/libs";
      }
    );
  };
}
