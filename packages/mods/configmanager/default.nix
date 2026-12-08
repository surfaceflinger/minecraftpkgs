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
      version = "1.1.6";
      src = fetchFromGitHub {
        owner = "TheBossMagnus";
        repo = "Config-Manager";
        rev = "1a83f95c83645d6f0e808e34de48e99b17bf4892"; # 1.1.6: untagged release commit
        hash = "sha256-xOimIHYGMLfGICSE65uslrGC/HYhaxPfMgfiEvrX9fw=";
      };
    };

    loaders = {
      fabric = {
        gradleInstallFlags = [ ":fabric:assemble" ];
        postPatch = ''
          sed -i "/include 'neoforge'/d; /include 'neoforge_coremod'/d" settings.gradle
        '';
        postInstall = ''
          mkdir -p $out/share/java
          find fabric/build/libs -maxdepth 1 -name '*.jar' -not -name '*-sources.jar' -not -name '*-javadoc.jar' -not -name '*-raw.jar' -exec cp {} $out/share/java/ \;
        '';
      };

      neoforge = {
        withLoomCache = true;
        gradleInstallFlags = [ ":neoforge_coremod:assemble" ];
        postPatch = ''
          sed -i "/include 'fabric'/d" settings.gradle
        '';
        postInstall = ''
          mkdir -p $out/share/java
          find neoforge_coremod/build/libs -maxdepth 1 -name '*.jar' -not -name '*-sources.jar' -not -name '*-javadoc.jar' -not -name '*-raw.jar' -exec cp {} $out/share/java/ \;
        '';
      };
    };
  };
}
