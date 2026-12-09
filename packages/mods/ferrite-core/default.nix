{ fetchFromGitHub, lib }:

{
  common = {
    license = lib.licenses.mit;
    purpose = [
      "client"
      "server"
    ];
  };

  versions."26.3" = {
    common = {
      version = "9.0.0";
      src = fetchFromGitHub {
        owner = "malte0811";
        repo = "FerriteCore";
        tag = "build-9.0.0";
        hash = "sha256-G96FAcT5RSZd+e6UiU3hLtmwQj/RILvRbnuvyCqGWeg=";
      };
    };

    loaders = {
      fabric = {
        withNeoFormCache = true;
        gradleInstallFlags = [ ":Fabric:assemble" ];
        postPatch = ''
          sed -i 's/^minecraft_version=26\.1$/minecraft_version=26.3/; s/^neo_form_version=26\.1-1$/neo_form_version=26.3-1/; s/^neo_version=26\.1\.0\.1-beta$/neo_version=26.3.0.23-beta/' gradle.properties
          sed -i 's/include("Common", "Fabric", "NeoForge")/include("Common", "Fabric")/' settings.gradle
        '';
        postInstall = ''
          mkdir -p $out/share/java
          find Fabric/build/libs -maxdepth 1 -name '*.jar' -not -name '*-sources.jar' -not -name '*-javadoc.jar' -not -name '*-raw.jar' -exec cp {} $out/share/java/ \;
        '';
      };

      neoforge = {
        gradleInstallFlags = [ ":NeoForge:assemble" ];
        postPatch = ''
          sed -i 's/^minecraft_version=26\.1$/minecraft_version=26.3/; s/^neo_form_version=26\.1-1$/neo_form_version=26.3-1/; s/^neo_version=26\.1\.0\.1-beta$/neo_version=26.3.0.23-beta/; s/^mdg_version=2\.0\.141$/mdg_version=2.0.147/' gradle.properties
          sed -i 's/include("Common", "Fabric", "NeoForge")/include("Common", "NeoForge")/' settings.gradle
        '';
        postInstall = ''
          mkdir -p $out/share/java
          find NeoForge/build/libs -maxdepth 1 -name '*.jar' -not -name '*-sources.jar' -not -name '*-javadoc.jar' -not -name '*-raw.jar' -exec cp {} $out/share/java/ \;
        '';
      };
    };
  };
}
