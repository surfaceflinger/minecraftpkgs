{ fetchFromGitHub, lib }:

{
  common = {
    license = lib.licenses.unlicense;
    purpose = [ "client" ];
    fabricApiVersion = "0.166.2+26.3";
  };

  versions."26.3" = {
    common.version = "3.0.10";

    loaders = {
      fabric = {
        src = fetchFromGitHub {
          owner = "squeek502";
          repo = "AppleSkin";
          rev = "66fcdb8b12820c9b1cf3147abfdcf5530559f62b"; # 3.0.10: 26.3-fabric head
          hash = "sha256-c41JrVpXbmqJDplj3tIX8PIhTpakgX7bLH1LvmJVYMs=";
        };
        gradleInstallFlags = [ "build" ];
        postPatch = ''
          sed -i 's/^fabric_api_version=.*/fabric_api_version=0.166.2+26.3/' gradle.properties
        '';
        postInstall = ''
          mkdir -p $out/share/java
          find build/libs -maxdepth 1 -name '*.jar' -not -name '*-sources.jar' -not -name '*-javadoc.jar' -not -name '*-raw.jar' -not -name '*-api.jar' -exec cp {} $out/share/java/ \;
        '';
      };

      neoforge = {
        withNeoGradleCache = true;
        src = fetchFromGitHub {
          owner = "squeek502";
          repo = "AppleSkin";
          rev = "8872c5d34d7c632535d6a97416ca7b72a1821eef"; # 3.0.10: 26.3-neoforge head
          hash = "sha256-DAuJRjYFFiv4KNtFMPe0AKQ/85AJ/+fcqJi4FgAxsgQ=";
        };
        postPatch = ''
          # NeoGradle's decompiler OOMs on 26.3 with the default heap.
          echo 'neogradle.subsystems.decompiler.maxMemory=4g' >> gradle.properties
          echo 'neogradle.subsystems.decompiler.maxThreads=4' >> gradle.properties
        '';
        postInstall = ''
          mkdir -p $out/share/java
          find build/libs -maxdepth 1 -name '*.jar' -not -name '*-sources.jar' -not -name '*-javadoc.jar' -not -name '*-raw.jar' -not -name '*-api.jar' -exec cp {} $out/share/java/ \;
        '';
      };
    };
  };
}
