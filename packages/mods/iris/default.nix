{ fetchFromGitHub, lib }:

{
  common = {
    license = [
      lib.licenses.lgpl3Only
      lib.licenses.agpl3Only # glsl-transformer
      lib.licenses.asl20 # jcpp
      lib.licenses.bsd3 # ANTLR runtime
    ];
    purpose = [ "client" ];
  };

  versions."26.3" = {
    common = {
      version = "1.12.3+26.3";
      licenseFiles = [
        "LICENSE"
        "LICENSE-DEPENDENCIES"
      ];
      src = fetchFromGitHub {
        owner = "IrisShaders";
        repo = "Iris";
        rev = "a396565ebed5bf46c8156c64a720a7b0e5526dc6"; # 1.12.3+26.3: 26.3-new head
        hash = "sha256-JeUdl0i1TDbxvkZlz2xrxmjhrB/5u/aoOqkHBOXC8xU=";
      };
      gradleFlags = [ "-Pbuild.release=true" ];
      withLoomCache = true;
    };

    loaders = lib.genAttrs [ "fabric" "neoforge" ] (loader: {
      gradleInstallFlags = [ ":${loader}:assemble" ];
      postPatch = ''
        sed -i 's/include("common", "fabric", "neoforge")/include("common", "${loader}")/' settings.gradle.kts
        sed -i 's/val FABRIC_API_VERSION by extra { ".*" }/val FABRIC_API_VERSION by extra { "0.166.2+26.3" }/' build.gradle.kts
      '';
    });
  };
}
