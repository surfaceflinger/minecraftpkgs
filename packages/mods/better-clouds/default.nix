{
  fetchFromGitHub,
  lib,
  gradle_9_7,
}:

{
  common = {
    license = lib.licenses.mpl20;
    purpose = [ "client" ];
    fabricApiVersion = "0.166.2+26.3";
  };

  versions."26.3" = {
    common = {
      version = "1.15.2";
      src = fetchFromGitHub {
        owner = "Qendolin";
        repo = "better-clouds";
        tag = "v1.15.2";
        hash = "sha256-ZY7LYjgpWHDL659GoNb4Xm1cQyDcmiqK6sDgiDtbCB4=";
      };
    };

    loaders = {
      fabric = {
        withNeoFormCache = true;
        gradle = gradle_9_7;
        gradleInstallFlags = [ ":fabric:build" ];
        postPatch = ''
          sed -i 's/^deps\.fabric_api=.*/deps.fabric_api=0.166.2+26.3/' gradle.properties
        '';
        postInstall = ''
          mkdir -p $out/share/java
          find fabric/build/libs -maxdepth 1 -name '*.jar' -not -name '*-sources.jar' -not -name '*-javadoc.jar' -not -name '*-raw.jar' -exec cp {} $out/share/java/ \;
        '';
      };

      neoforge = {
        withLoomCache = true;
        gradle = gradle_9_7;
        gradleInstallFlags = [ ":neoforge:build" ];
        postPatch = ''
          sed -i 's/^deps\.fabric_api=.*/deps.fabric_api=0.166.2+26.3/' gradle.properties
        '';
        postInstall = ''
          mkdir -p $out/share/java
          find neoforge/build/libs -maxdepth 1 -name '*.jar' -not -name '*-sources.jar' -not -name '*-javadoc.jar' -not -name '*-raw.jar' -exec cp {} $out/share/java/ \;
        '';
      };
    };
  };
}
