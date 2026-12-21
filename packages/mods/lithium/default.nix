{ fetchFromGitHub, lib }:

{
  common = {
    license = lib.licenses.lgpl3Only;
    purpose = [
      "client"
      "server"
    ];
  };

  versions."26.3" = {
    common = {
      version = "0.26.6+26.3";
      src = fetchFromGitHub {
        owner = "caffeinemc";
        repo = "lithium-fabric";
        rev = "5798146030574f26926cb4567b0e0599786ff22e"; # 0.26.6: last 26.3 commit; tag points at 26.4 port
        hash = "sha256-TXTaeDzPNth2TQmTDJswUFOGSEpm/46l6fo2d5hEt5o=";
      };
    };

    loaders = {
      fabric = {
        gradleInstallFlags = [ ":fabric:assemble" ];
        postPatch = ''
          sed -i '/^include("neoforge")$/d' settings.gradle.kts
          sed -i 's/"0.160.5+26.3"/"0.166.2+26.3"/' build.gradle.kts
          sed -i 's/providers\.environmentVariable("RELEASE_WORKFLOW")\.isPresent/true/' build.gradle.kts
        '';
      };

      neoforge = {
        withLoomCache = true;
        gradleInstallFlags = [ ":neoforge:assemble" ];
        postPatch = ''
          sed -i '/^include("fabric")$/d' settings.gradle.kts
          sed -i 's/"0.160.5+26.3"/"0.166.2+26.3"/' build.gradle.kts
          sed -i 's/providers\.environmentVariable("RELEASE_WORKFLOW")\.isPresent/true/' build.gradle.kts
        '';
      };
    };
  };
}
