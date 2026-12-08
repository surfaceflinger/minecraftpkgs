{ fetchFromGitHub }:

{
  versions."26.3".loaders.fabric = {
    version = "1.14.4+kotlin.2.5.0";
    src = fetchFromGitHub {
      owner = "FabricMC";
      repo = "fabric-language-kotlin";
      rev = "1.14.4+kotlin.2.5.0";
      hash = "sha256-c7wJLAK6DCnRdX+wybiaCbeziJ5rcmo+j9DZzECav9M=";
    };
    postPatch = ''
      sed -i 's/minecraftVersion=26.2/minecraftVersion=26.3/' gradle.properties
    '';
    postInstall = ''
      mkdir -p $out/share/java
      find build/libs -maxdepth 1 -name '*.jar' -not -name '*-sources.jar' -exec cp {} $out/share/java/ \;
    '';
  };
}
