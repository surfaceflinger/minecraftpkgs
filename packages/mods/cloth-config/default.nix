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
      version = "26.3.161";
      src = fetchFromGitHub {
        owner = "shedaniel";
        repo = "ClothConfig";
        rev = "dc5423f3e3e9009c2e6e3e0758a7919bc3de068e"; # 26.3.161: untagged release commit
        hash = "sha256-wW1pxmvHzQVZUBvo6QeZxyw80i8e+aZIiygLavEugiY=";
      };
      fabricApiVersion = "0.166.2+26.3";
    };

    loaders = {
      fabric = {
        gradleInstallFlags = [ ":fabric:assemble" ];
        postPatch = ''
          sed -i '/^include("neoforge")$/d' settings.gradle
          sed -i 's/"9999"/"161"/' build.gradle
          sed -i 's/^fabric_api_version=.*/fabric_api_version=0.166.2+26.3/' gradle.properties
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
          sed -i '/^include("fabric")$/d' settings.gradle
          sed -i 's/"9999"/"161"/' build.gradle
          sed -i 's/^fabric_api_version=.*/fabric_api_version=0.166.2+26.3/' gradle.properties
        '';
        postInstall = ''
          mkdir -p $out/share/java
          find neoforge/build/libs -maxdepth 1 -name '*.jar' -not -name '*-sources.jar' -not -name '*-javadoc.jar' -not -name '*-raw.jar' -exec cp {} $out/share/java/ \;
        '';
      };
    };
  };
}
