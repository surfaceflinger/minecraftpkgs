{ fetchFromGitHub, lib }:

{
  common = {
    license = lib.licenses.mit;
    purpose = [ "client" ];
  };

  versions."26.3" = {
    common = {
      version = "5.0.1";
      src = fetchFromGitHub {
        owner = "Kira-NT";
        repo = "cubes-without-borders";
        tag = "v5.0.1";
        hash = "sha256-iKJmvcMTZorOGqOTExRi65IPpCBloo5edhsVZ/x318M=";
      };
    };

    shared = {
      loader = "fabric";
      jar = "cwb-5.0.1+26.3.jar";
      gradleInstallFlags = [ ":26.3:build" ];
      patches = [ ./patches/common.patch ];
      postConfigureExtra = ''
        for f in "$GRADLE_USER_HOME"/init.d/*-init.gradle; do
          sed -i '/^gradle\.projectsLoaded {/,/^}/d' "$f"
        done
      '';
      jarDir = "versions/26.3/build/libs";
      excludeJars = [
        "*-dev.jar"
        "*-shadow.jar"
      ];
    };

    loaders = {
      fabric = { };
      neoforge = { };
    };
  };
}
