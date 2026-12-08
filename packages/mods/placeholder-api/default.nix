{ fetchFromGitHub }:

{
  versions."26.3".loaders.fabric = {
    version = "3.2.0+26.3";
    src = fetchFromGitHub {
      owner = "Patbox";
      repo = "TextPlaceholderAPI";
      rev = "3.2.0+26.3";
      hash = "sha256-HadbfcU+tUwhtKSH2keH72Or1Q7kyU4l9yRL509b1BI=";
    };
    postPatch = ''
      sed -i 's/minecraft_version=26.3-pre-3/minecraft_version=26.3/' gradle.properties
    '';
    postInstall = ''
      mkdir -p $out/share/java
      find build/libs -maxdepth 1 -name '*.jar' -not -name '*-sources.jar' -exec cp {} $out/share/java/ \;
    '';
  };
}
