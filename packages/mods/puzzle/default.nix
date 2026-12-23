{ fetchFromGitHub, lib }:

{
  common = {
    license = lib.licenses.mit;
    purpose = [ "client" ];
  };

  versions."26.3" = {
    common = {
      version = "2.3.1+26.3";
      licenseFiles = [ "LICENSE" ];
      src = fetchFromGitHub {
        owner = "PuzzleMC";
        repo = "Puzzle";
        rev = "ab45b33cf58acdb0f5b8903f5eaebfc072ff6dfc"; # 2.3.1+26.3: multiversion head, no 26.3 tag
        hash = "sha256-XDgqGpRcivnBfUMGLjpuo/V+Jj2vL4cULXUXGPYxxCA=";
      };
      withStonecutter = true;
      gradleFlags = [ "--no-configuration-cache" ];
    };

    loaders = lib.genAttrs [ "fabric" "neoforge" ] (loader: {
      gradleInstallFlags = [ ":26.3-${loader}:build" ];
      patches = [ ./patches/${loader}.patch ];
      jarDir = "versions/26.3-${loader}/build/libs";
    });
  };
}
