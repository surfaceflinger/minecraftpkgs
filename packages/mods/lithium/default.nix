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
      version = "0.26.5+26.3";
      src = fetchFromGitHub {
        owner = "caffeinemc";
        repo = "lithium-fabric";
        tag = "mc26.3-0.26.5";
        hash = "sha256-pqywJwjO/VZEClflA/YWWJjYaqBvQ+Xni7v+gWJFSPU=";
      };
      fabricApiVersion = "0.166.2+26.3";
    };

    loaders = {
      fabric = {
        gradleInstallFlags = [ ":fabric:assemble" ];
        postPatch = ''
          sed -i '/^include("neoforge")$/d' settings.gradle.kts
          sed -i 's/"0.160.5+26.3"/"0.166.2+26.3"/' build.gradle.kts
        '';
      };

      neoforge = {
        withLoomCache = true;
        gradleInstallFlags = [ ":neoforge:assemble" ];
        postPatch = ''
          sed -i '/^include("fabric")$/d' settings.gradle.kts
          sed -i 's/"0.160.5+26.3"/"0.166.2+26.3"/' build.gradle.kts
        '';
      };
    };
  };
}
