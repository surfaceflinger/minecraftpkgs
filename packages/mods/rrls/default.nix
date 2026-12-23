{
  caches,
  fetchFromGitHub,
  lib,
}:

{
  common = {
    license = lib.licenses.osl3;
    purpose = [ "client" ];
  };

  versions."26.3" = {
    common = {
      version = "5.3.0+mc26.3";
      src = fetchFromGitHub {
        owner = "dima-dencep";
        repo = "rrls";
        tag = "26.3-5.3.0";
        hash = "sha256-8z/OkuXq5kssDlArMzzhy5fkPxWQW5RjHpSmdqsIDEE=";
      };
    };

    shared = {
      loader = "fabric";
      jar = "rrls-5.3.0+mc.26.3.jar";
      withLoomCache = false;
      loomDependencies = caches.fabric { minecraftVersion = "26.3"; };
      gradleInstallFlags = [ "assemble" ];
      postConfigureExtra = ''
        cache="$GRADLE_USER_HOME/caches/unimined"
        mc="$cache/net/minecraft/minecraft/26.3"
        install -Dm644 "$loomDependencies/mojang_versions_manifest.json" "$cache/manifest.json"
        install -Dm644 "$loomDependencies/26.3/mojang_minecraft_info.json" "$mc/version.json"
        for side in client server; do
          install -Dm644 "$loomDependencies/26.3/minecraft-$side.jar" "$mc/minecraft-26.3-$side.jar"
        done
        install -Dm644 -t "$cache/net/fabricmc/fabric-api/fabric-api/0.166.2+26.3" "$loomDependencies/fabric-api/fabric-api-0.166.2+26.3.pom"
      '';
      postInstall = ''
        mkdir -p $out/share/java
        cp build/libs/rrls-5.3.0+mc.26.3.jar $out/share/java/
      '';
    };

    loaders = {
      fabric = { };
      neoforge = { };
    };
  };
}
