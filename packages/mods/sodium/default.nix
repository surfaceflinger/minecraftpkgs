{ fetchFromGitHub }:

{
  common = {
    license = {
      fullName = "PolyForm Shield License 1.0.0";
      shortName = "PolyForm-Shield-1.0.0";
      url = "https://polyformproject.org/licenses/shield/1.0.0/";
      free = false;
    };
    purpose = [ "client" ];
  };

  versions."26.3" = {
    common = {
      version = "0.9.4+26.3";
      src = fetchFromGitHub {
        owner = "CaffeineMC";
        repo = "sodium";
        rev = "mc26.3-0.9.4";
        hash = "sha256-ekRgzVxp+5SZ0HXLX0K5i0APoCqKeWagD5SRjq00Wos=";
      };
      fabricApiVersion = "0.166.2+26.3";
      postInstall = ''
        mkdir -p $out/share/java
        find build/mods -maxdepth 1 -name '*.jar' -not -name '*-sources.jar' -not -name '*-javadoc.jar' -not -name '*-raw.jar' -exec cp {} $out/share/java/ \;
      '';
    };

    loaders = {
      fabric = {
        gradleInstallFlags = [ ":fabric:assemble" ];
        postPatch = ''
          sed -i '/^include("neoforge")$/d' settings.gradle.kts
        '';
      };

      neoforge = {
        withLoomCache = true;
        gradleInstallFlags = [ ":neoforge:assemble" ];
        postPatch = ''
          sed -i '/^include("fabric")$/d' settings.gradle.kts
        '';
      };
    };
  };
}
