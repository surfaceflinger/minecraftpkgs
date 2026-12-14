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
      version = "26.3.172";
      src = fetchFromGitHub {
        owner = "shedaniel";
        repo = "ClothConfig";
        rev = "bbefbaa842e24272777c798158084585f58ec857"; # 26.3.172: v26.3 head
        hash = "sha256-GGXS+p68FRPpaLsrnDBsFkEIoX39A1rjsYlIyAZpoHQ=";
      };
      fabricApiVersion = "0.166.2+26.3";
    };

    loaders = {
      fabric = {
        gradleInstallFlags = [ ":fabric:assemble" ];
        patches = [ ./patches/fabric.patch ];
        postInstall = ''
          mkdir -p $out/share/java
          find fabric/build/libs -maxdepth 1 -name '*.jar' -not -name '*-sources.jar' -not -name '*-javadoc.jar' -not -name '*-raw.jar' -exec cp {} $out/share/java/ \;
        '';
      };

      neoforge = {
        withLoomCache = true;
        gradleInstallFlags = [ ":neoforge:assemble" ];
        patches = [ ./patches/neoforge.patch ];
        postInstall = ''
          mkdir -p $out/share/java
          find neoforge/build/libs -maxdepth 1 -name '*.jar' -not -name '*-sources.jar' -not -name '*-javadoc.jar' -not -name '*-raw.jar' -exec cp {} $out/share/java/ \;
        '';
      };
    };
  };
}
