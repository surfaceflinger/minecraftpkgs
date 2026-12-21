{ fetchFromGitHub, lib }:

{
  common = {
    license = lib.licenses.unfree;
    purpose = [ "client" ];
  };

  versions."26.3".loaders.fabric = {
    version = "2.6.0+26.3";
    src = fetchFromGitHub {
      owner = "IMB11-Mods";
      repo = "JavaEditionMods";
      tag = "mru/v1.0.45";
      hash = "sha256-OeS4W9Ofe52lUt4GPeORuW9W5/43AIezb8OIDGuqM5g=";
    };
    withStonecutter = true;
    gradleInstallFlags = [ ":sounds:26.3-fabric:assemble" ];
    patches = [ ./patches/fabric.patch ];
    jarDir = "sounds/versions/26.3-fabric/build/libs";
  };
}
