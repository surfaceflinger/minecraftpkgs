{
  fetchFromGitHub,
  lib,
  replaceVars,
}:

{
  common = {
    license = lib.licenses.lgpl3Only;
    purpose = [ "client" ];
  };

  versions."26.3" = {
    common = {
      version = "4.7.1+26.3";
      src = fetchFromGitHub {
        owner = "decce6";
        repo = "Ixeris";
        tag = "4.7.1";
        hash = "sha256-1z3x4QIn/mTmEIDtB+3ds5yIiAAqLTKpm0Jr1lRWGi8=";
      };
      withStonecutter = true;
      gradleFlags = [ "--no-configuration-cache" ];
    };

    loaders = lib.genAttrs [ "fabric" "neoforge" ] (
      loader:
      let
        neo = loader == "neoforge";
        task = if neo then "jijShadowJar" else "shadowJar";
      in
      {
        gradleInstallFlags = [ ":26.3-${loader}:${task}" ];
        patches = [
          ./patches/common.patch
          (replaceVars ./patches/loader.patch {
            inherit loader;
            platform = if neo then "neoforge" else "fabricUnobfuscated";
            service = lib.optionalString neo ''includeBuild("service-neoforge-v2")'';
          })
        ]
        ++ lib.optional neo ./patches/neoforge.patch;
        postInstall = ''
          mkdir -p $out/share/java
          cp versions/26.3-${loader}/build/libs/Ixeris-4.7.1+26.3-${loader}.jar $out/share/java/
        '';
      }
    );
  };
}
