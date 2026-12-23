{
  lib,
  mojang,
  builderHelpers,
  gradleJdk25,
  gradle_9,
}:

{
  minecraftVersion,
  buildMinecraftVersion ? minecraftVersion,
  withNeoGradleCache ? false,
  ...
}@args:

let
  mc = mojang.getVersion buildMinecraftVersion;
in
builderHelpers.mkModBuild (
  {
    buildJdk = gradleJdk25;
    gradle = gradle_9;
    withToolchains = true;
    withNeoFormCache = !withNeoGradleCache;
    # NeoGradle's userdev cache always downloads; seed it and skip those tasks offline.
    postConfigure = lib.optionalString withNeoGradleCache ''
      seed_minecraft_cache() {
        local cache="$1/caches/minecraft"
        local version="$cache/versions/${buildMinecraftVersion}"
        install -Dm644 ${mojang.launcherManifest} "$cache/launcher_metadata.json"
        install -Dm644 ${mc.manifestFile} "$version/metadata.json"
        install -Dm644 ${mc.clientJar} "$version/client.jar"
        install -Dm644 ${mc.serverJar} "$version/server.jar"
      }
      seed_minecraft_cache "$GRADLE_USER_HOME"
      for d in "$PWD" "$PWD"/*/ "$PWD"/versions/*/; do
        [ -f "$d/build.gradle" ] || [ -f "$d/build.gradle.kts" ] || [ -f "$d/gradle.properties" ] || continue
        seed_minecraft_cache "$d/.gradle"
      done
      mkdir -p "$GRADLE_USER_HOME/init.d"
      cat > "$GRADLE_USER_HOME/init.d/offline-minecraft-cache.gradle" <<'EOF'
      gradle.taskGraph.whenReady { graph ->
          graph.allTasks.findAll { it.name.startsWith("cacheVersionExecutable") }.each { it.enabled = false }
      }
      EOF
    '';
  }
  // builtins.removeAttrs args [ "withNeoGradleCache" ]
  // lib.optionalAttrs withNeoGradleCache {
    # Vineflower can emit incomplete sources if too many workers share its 4 GiB heap.
    gradleFlags = (args.gradleFlags or [ ]) ++ [ "-Pneogradle.subsystems.decompiler.maxThreads=4" ];
  }
)
