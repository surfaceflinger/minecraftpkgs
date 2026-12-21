{ fetchFromGitHub, lib }:

{
  common = {
    license = lib.licenses.mit;
    purpose = [ "client" ];
  };

  versions."26.3" = {
    common = {
      version = "2.3.1+26.3";
      src = fetchFromGitHub {
        owner = "PuzzleMC";
        repo = "Puzzle";
        rev = "ab45b33cf58acdb0f5b8903f5eaebfc072ff6dfc"; # 2.3.1+26.3: multiversion head, no 26.3 tag
        hash = "sha256-XDgqGpRcivnBfUMGLjpuo/V+Jj2vL4cULXUXGPYxxCA=";
      };
      withStonecutter = true;
      gradleFlags = [ "--no-configuration-cache" ];
    };

    loaders = {
      fabric = {
        gradleInstallFlags = [ ":26.3-fabric:build" ];
        patches = [ ./patches/fabric.patch ];
        jarDir = "versions/26.3-fabric/build/libs";
      };

      neoforge = {
        gradleInstallFlags = [ ":26.3-neoforge:build" ];
        patches = [ ./patches/neoforge.patch ];
        jarDir = "versions/26.3-neoforge/build/libs";
      };
    };
  };
}
