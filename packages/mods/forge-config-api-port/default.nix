{ fetchFromGitHub, lib }: {
  common = {
    license = lib.licenses.mpl20;
    purpose = [
      "client"
      "server"
    ];
    fabricApiVersion = "0.166.2+26.3";
  };

  versions."26.3" = {
    common = {
      version = "26.3.1";
      src = fetchFromGitHub {
        owner = "Fuzss";
        repo = "forgeconfigapiport";
        tag = "v26.3.1-mc26.3.x";
        hash = "sha256-TYiegCSwj6ZVBh1lP+jLGIuyCUpC4gAc60JyP5COqDI=";
      };
    };

    loaders = {
      fabric = {
        withNeoFormCache = true;
        gradleFlags = [
          "-I"
          "toolchain.gradle"
        ];
        gradleInstallFlags = [ ":Fabric:assemble" ];
        patches = [ ./patches/fabric.patch ];
        postInstall = ''
          mkdir -p $out/share/java
          find Fabric/build/libs -maxdepth 1 -name '*.jar' -not -name '*-sources.jar' -not -name '*-javadoc.jar' -not -name '*-raw.jar' -exec cp {} $out/share/java/ \;
        '';
      };

      neoforge = {
        gradleFlags = [
          "-I"
          "toolchain.gradle"
        ];
        gradleInstallFlags = [ ":NeoForge:assemble" ];
        # 26.3-v5 matches the 26.3.1 release; later catalogs moved past FML's SERVER enum.
        patches = [ ./patches/neoforge.patch ];
        postInstall = ''
          mkdir -p $out/share/java
          find NeoForge/build/libs -maxdepth 1 -name '*.jar' -not -name '*-sources.jar' -not -name '*-javadoc.jar' -not -name '*-raw.jar' -exec cp {} $out/share/java/ \;
        '';
      };
    };
  };
}
