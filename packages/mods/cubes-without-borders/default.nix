{
  fetchFromGitHub,
  lib,
  loaders,
}:

let
  commonBuild = loaders.fabric {
    pname = "cubes-without-borders";
    version = "5.0.1";
    license = lib.licenses.mit;
    purpose = [ "client" ];
    src = fetchFromGitHub {
      owner = "Kira-NT";
      repo = "cubes-without-borders";
      tag = "v5.0.1";
      hash = "sha256-iKJmvcMTZorOGqOTExRi65IPpCBloo5edhsVZ/x318M=";
    };
    lockFile = ./locks/fabric-26_3.lock;
    minecraftVersion = "26.3";
    gradleInstallFlags = [ ":26.3:build" ];
    patches = [ ./patches/common.patch ];
    postConfigureExtra = ''
      for f in "$GRADLE_USER_HOME"/init.d/*-init.gradle; do
        sed -i '/^gradle\.projectsLoaded {/,/^}/d' "$f"
      done
    '';
    postInstall = ''
      mkdir -p $out/share/java
      find versions/26.3/build/libs -maxdepth 1 -name '*.jar' \
        -not -name '*-sources.jar' -not -name '*-javadoc.jar' -not -name '*-raw.jar' \
        -not -name '*-dev.jar' -not -name '*-shadow.jar' \
        -exec cp {} $out/share/java/ \;
    '';
  };
in
{
  lockTarget = commonBuild;

  common = {
    license = lib.licenses.mit;
    purpose = [ "client" ];
  };

  versions."26.3" = {
    common.version = "5.0.1";

    loaders = {
      fabric.prebuilt = {
        src = "${commonBuild}/share/java/cwb-5.0.1+26.3.jar";
        name = "cwb-5.0.1+26.3.jar";
      };

      neoforge.prebuilt = {
        src = "${commonBuild}/share/java/cwb-5.0.1+26.3.jar";
        name = "cwb-5.0.1+26.3.jar";
      };
    };
  };
}
