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
      version = "3.9.12+26.3";
      src = fetchFromGitHub {
        owner = "isXander";
        repo = "YetAnotherConfigLib";
        rev = "830a955d6e63368ed215a93e33a1c7cd97d05e4d"; # 3.9.12: main head
        hash = "sha256-AubWTC0Lttbyo/qQDZSszlS6fOs88KsNzFPg2fkg9tI=";
      };
    };

    loaders = {
      fabric = {
        gradleInstallFlags = [ ":26.3-fabric:assemble" ];
        patches = [ ./patches/fabric.patch ];
        jarDir = "versions/26.3-fabric/build/libs";
      };

      neoforge = {
        gradleInstallFlags = [ ":26.3-neoforge:assemble" ];
        patches = [ ./patches/neoforge.patch ];
        jarDir = "versions/26.3-neoforge/build/libs";
      };
    };
  };
}
