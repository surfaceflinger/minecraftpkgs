{
  fetchFromGitHub,
  gradle_9_7,
  lib,
}:

{
  common = {
    license = lib.licenses.mit;
    purpose = [ "client" ];
  };

  versions."26.3" = {
    common = {
      version = "4.0.5";
      licenseFiles = [ "LICENSE" ];
      src = fetchFromGitHub {
        owner = "PigCart";
        repo = "particle-rain";
        tag = "v4.0.5";
        hash = "sha256-NlInjZ2FNw6GaflHRSQuz5KwRvx1a2IqBx9pDDzimNs=";
      };
      withStonecutter = true;
    };

    loaders = {
      fabric = {
        gradleInstallFlags = [ ":26.3-fabric:assemble" ];
        patches = [
          ./patches/common.patch
          ./patches/fabric.patch
        ];
        postPatch = ''
          sed -i 's/0.161.0+26.3/0.166.2+26.3/' stonecutter.properties.toml
        '';
        jarDir = "versions/26.3-fabric/build/libs";
      };

      neoforge = {
        gradle = gradle_9_7;
        gradleInstallFlags = [ ":26.3-neoforge:assemble" ];
        patches = [
          ./patches/common.patch
          ./patches/neoforge.patch
        ];
        jarDir = "versions/26.3-neoforge/build/libs";
      };
    };
  };
}
