{ fetchFromGitHub }:

{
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
        cp build/mods/*.jar $out/share/java/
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
