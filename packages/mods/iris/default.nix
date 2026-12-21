{
  fetchFromGitHub,
  lib,
  gradleJdk25,
}:

{
  common = {
    license = lib.licenses.lgpl3Only;
    purpose = [ "client" ];
    fabricApiVersion = "0.166.2+26.3";
  };

  versions."26.3" = {
    common = {
      version = "1.12.3+26.3";
      src = fetchFromGitHub {
        owner = "IrisShaders";
        repo = "Iris";
        rev = "a396565ebed5bf46c8156c64a720a7b0e5526dc6"; # 1.12.3+26.3: 26.3-new head
        hash = "sha256-JeUdl0i1TDbxvkZlz2xrxmjhrB/5u/aoOqkHBOXC8xU=";
      };
    };

    loaders = {
      fabric = {
        buildJdk = gradleJdk25;
        gradleFlags = [
          "-Pbuild.release=true"
          "-Porg.gradle.java.installations.paths=${gradleJdk25}"
          "-Porg.gradle.java.installations.auto-detect=false"
        ];
        gradleInstallFlags = [ ":fabric:assemble" ];
        postPatch = ''
          sed -i 's/include("common", "fabric", "neoforge")/include("common", "fabric")/' settings.gradle.kts
          sed -i 's/val FABRIC_API_VERSION by extra { ".*" }/val FABRIC_API_VERSION by extra { "0.166.2+26.3" }/' build.gradle.kts
        '';
      };

      neoforge = {
        withLoomCache = true;
        gradleFlags = [ "-Pbuild.release=true" ];
        gradleInstallFlags = [ ":neoforge:assemble" ];
        postPatch = ''
          sed -i 's/include("common", "fabric", "neoforge")/include("common", "neoforge")/' settings.gradle.kts
          sed -i 's/val FABRIC_API_VERSION by extra { ".*" }/val FABRIC_API_VERSION by extra { "0.166.2+26.3" }/' build.gradle.kts
        '';
      };
    };
  };
}
