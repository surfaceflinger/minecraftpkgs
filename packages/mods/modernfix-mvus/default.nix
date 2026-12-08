{ fetchFromGitHub }:

{
  versions."26.3".loaders = {
    fabric = {
      version = "5.27.21-build.1";
      src = fetchFromGitHub {
        owner = "coredex-source";
        repo = "ModernFix---mVUS";
        rev = "6098e7ae44fb9c7f484ae77d97570b212d5f2f4d";
        hash = "sha256-2grIeLYpZuKvBB2jRxaEl+9N0N5SAsluB1REeh6CWHY=";
      };
      postInstall = ''
        mkdir -p $out/share/java
        find build/libs -maxdepth 1 -name '*.jar' -not -name '*-sources.jar' -exec cp {} $out/share/java/ \;
      '';
    };

    neoforge = {
      version = "5.27.23+mc26.3";
      src = fetchFromGitHub {
        owner = "coredex-source";
        repo = "ModernFix---mVUS";
        rev = "43a6939a8a8fd975a34c47b69908d2c90dac5fc9";
        hash = "sha256-A50HBtKd6be1Nb6sb4Vfd7xC5FeaGG9mDmJjB3SBEZQ=";
      };
      gradleFlags = [ "--no-configuration-cache" ];
      postPatch = ''
        sed -i 's/version = gitVersion.get()/version = "5.27.23+mc26.3"/' build.gradle.kts
      '';
    };
  };
}
