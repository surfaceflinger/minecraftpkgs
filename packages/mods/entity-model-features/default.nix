{
  caches,
  fetchFromGitHub,
  gradleJdk21,
  gradleJdk25,
  gradle_9_4,
  lib,
}:

let
  cache = version: caches.fabric { minecraftVersion = version; };

  essentialLoomCache = ''
    mkdir -p "$GRADLE_USER_HOME/caches/essential-loom"
    for cache in \
      ${cache "26.3"} \
      ${cache "1.21.9"} \
      ${cache "1.21.11"} \
      ${cache "26.1"} \
      ${cache "26.2"}
    do
      cp -r "$cache"/. "$GRADLE_USER_HOME/caches/essential-loom/"
    done
    chmod -R u+w "$GRADLE_USER_HOME/caches/essential-loom"
    for entry in 1.21.9:40545 1.21.11:40545; do
      v="''${entry%%:*}"
      hash="''${entry##*:}"
      target="$GRADLE_USER_HOME/caches/essential-loom/$v/layered/working_dir/layered_hash_$hash/mojang"
      mkdir -p "$target"
      cp "$GRADLE_USER_HOME/caches/essential-loom/$v/client.txt" "$GRADLE_USER_HOME/caches/essential-loom/$v/server.txt" "$target/"
      chmod -R u+w "$target"
    done
  '';
in
{
  common = {
    license = lib.licenses.lgpl3Only;
    purpose = [ "client" ];
  };

  versions."26.3" = {
    common = {
      version = "3.3.17";
      src = fetchFromGitHub {
        owner = "Traben-0";
        repo = "Entity_Model_Features";
        tag = "v3.3.17";
        hash = "sha256-t2f03GYzYSHlaAxus0YTbvs5GXYrJuwWKRC27iJjVtw=";
      };
      gradle = gradle_9_4;
      gradleFlags = [
        "--no-configuration-cache"
        "-Porg.gradle.java.installations.paths=${gradleJdk21},${gradleJdk25}"
        "-Porg.gradle.java.installations.auto-detect=false"
      ];
      postConfigureExtra = essentialLoomCache;
    };

    loaders = {
      fabric = {
        gradleInstallFlags = [ ":26.3-fabric:build" ];
        patches = [ ./patches/fabric.patch ];
        postInstall = ''
          mkdir -p $out/share/java
          find versions/26.3-fabric/build/libs -maxdepth 1 -name '*.jar' -not -name '*-sources.jar' -not -name '*-javadoc.jar' -not -name '*-raw.jar' -exec cp {} $out/share/java/ \;
        '';
      };

      neoforge = {
        gradleInstallFlags = [ ":26.3-neoforge:build" ];
        patches = [ ./patches/neoforge.patch ];
        postInstall = ''
          mkdir -p $out/share/java
          find versions/26.3-neoforge/build/libs -maxdepth 1 -name '*.jar' -not -name '*-sources.jar' -not -name '*-javadoc.jar' -not -name '*-raw.jar' -exec cp {} $out/share/java/ \;
        '';
      };
    };
  };
}
