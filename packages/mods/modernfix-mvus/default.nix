{ fetchFromGitHub, lib }:

{
  common = {
    license = lib.licenses.lgpl3Plus;
    purpose = [
      "client"
      "server"
    ];
  };

  versions."26.3".loaders = {
    fabric = {
      version = "5.27.21-build.2";
      src = fetchFromGitHub {
        owner = "coredex-source";
        repo = "ModernFix---mVUS";
        rev = "4c4166a3043c65847c5aafa7d03f25c200fccd2c"; # 5.27.21-build.2: fabric/26.3 head
        hash = "sha256-v04VolQeK5C1cFrcKOx49YCdV8A44mGro7Da590F/Sk=";
      };
    };

    neoforge = {
      version = "5.27.23+mc26.3";
      licenseFiles = [ "LICENSE" ];
      src = fetchFromGitHub {
        owner = "coredex-source";
        repo = "ModernFix---mVUS";
        rev = "43a6939a8a8fd975a34c47b69908d2c90dac5fc9"; # 5.27.23+mc26.3: NeoForge 26.3.0.76 fix
        hash = "sha256-A50HBtKd6be1Nb6sb4Vfd7xC5FeaGG9mDmJjB3SBEZQ=";
      };
      gradleFlags = [ "--no-configuration-cache" ];
      # Reproducibility: sort annotation-processor generated mixin names deterministically.
      patches = [ ./patches/neoforge.patch ];
      postPatch = ''
        sed -i 's/version = gitVersion.get()/version = "5.27.23+mc26.3"/' build.gradle.kts
      '';
    };
  };
}
