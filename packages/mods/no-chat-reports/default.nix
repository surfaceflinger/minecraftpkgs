{ fetchFromGitHub, lib }:

{
  common = {
    license = lib.licenses.wtfpl;
    purpose = [
      "client"
      "server"
    ];
  };

  versions."26.3" = {
    common = {
      version = "MC26.3-v2.21.3";
      src = fetchFromGitHub {
        owner = "Aizistral-Studios";
        repo = "No-Chat-Reports";
        rev = "ddbb6c45096a85665796b37a3b74eab5f9d23c31"; # MC26.3-v2.21.3: 26.3-Unified head
        hash = "sha256-aTGXCGAh0p2N82jdmoT6xx6Agttlv7ZlE1STroObY2s=";
      };
    };

    loaders = {
      fabric = {
        postPatch = ''
          sed -i "/include('forge')/d; /project(\":forge\")/d; /include('neoforge')/d; /project(\":neoforge\")/d" settings.gradle
        '';
      };

      neoforge = {
        withLoomCache = true;
        withNeoGradleCache = true;
        # Reproducibility: NeoGradle rewrites the jar with current timestamps.
        normalizeJars = true;
        gradleInstallFlags = [ ":neoforge:assemble" ];
        postPatch = ''
          sed -i "/include('forge')/d; /project(\":forge\")/d" settings.gradle
        '';
        jarDir = "neoforge/build/libs";
      };
    };
  };
}
