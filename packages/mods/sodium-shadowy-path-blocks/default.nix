{
  fetchFromGitHub,
  lib,
  gradleJdk25,
}:

{
  common = {
    license = lib.licenses.lgpl3Only;
    purpose = [ "client" ];
  };

  versions."26.3" = {
    common = {
      version = "8.1.0";
      src = fetchFromGitHub {
        owner = "Rynnavinx";
        repo = "sodium-shadowy-path-blocks";
        tag = "8.1.0";
        hash = "sha256-8zzpWFAK4kiQrz2qrLAumL6dvKOL31BgZ4PEdZIr1Ws=";
      };
    };

    loaders = {
      fabric = {
        buildJdk = gradleJdk25;
        gradleFlags = [
          "-Porg.gradle.java.installations.paths=${gradleJdk25}"
          "-Porg.gradle.java.installations.auto-detect=false"
        ];
        gradleInstallFlags = [ ":fabric:assemble" ];
        postPatch = ''
          sed -i "/^include('neoforge')$/d" settings.gradle
        '';
        postInstall = ''
          mkdir -p $out/share/java
          find fabric/build/libs -maxdepth 1 -name '*.jar' -not -name '*-sources.jar' -not -name '*-javadoc.jar' -not -name '*-raw.jar' -exec cp {} $out/share/java/ \;
        '';
      };

      neoforge = {
        withLoomCache = true;
        gradleInstallFlags = [ ":neoforge:assemble" ];
        postPatch = ''
          sed -i "/^include('fabric')$/d" settings.gradle
        '';
        postInstall = ''
          mkdir -p $out/share/java
          find neoforge/build/libs -maxdepth 1 -name '*.jar' -not -name '*-sources.jar' -not -name '*-javadoc.jar' -not -name '*-raw.jar' -exec cp {} $out/share/java/ \;
        '';
      };
    };
  };
}
