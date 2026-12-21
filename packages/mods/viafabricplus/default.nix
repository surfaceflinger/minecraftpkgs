{ fetchFromGitHub, lib }:

{
  common = {
    license = lib.licenses.gpl3Only;
    purpose = [ "client" ];
  };

  versions."26.3".loaders.fabric = {
    version = "5.1.5";
    src = fetchFromGitHub {
      owner = "ViaVersion";
      repo = "ViaFabricPlus";
      tag = "5.1.5";
      hash = "sha256-vcJQjFa72gEw3vVyPZggCaTa37q+shSvCQxPBpHFi9o=";
    };
    gradleInstallFlags = [ ":assemble" ];
    # Gradle resolves timestamped snapshot coordinates under the -SNAPSHOT directory.
    lockFile = builtins.toFile "viafabricplus-fabric-26_3.lock" (
      builtins.replaceStrings
        [ ''"com.viaversion:viaversion-common:5.13.1-20261212.100612-5"'' ]
        [ ''"com.viaversion:viaversion-common:5.13.1-SNAPSHOT"'' ]
        (builtins.readFile ./locks/fabric-26_3.lock)
    );
  };
}
