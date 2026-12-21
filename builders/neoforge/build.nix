{
  lib,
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

builderHelpers.mkModBuild (
  {
    buildJdk = gradleJdk25;
    gradle = gradle_9;
    withToolchains = true;
    withNeoFormCache = true;
    # NeoGradle's userdev cache always downloads; seed it and skip those tasks offline.
    postConfigure = lib.optionalString withNeoGradleCache ''
      seed_minecraft_cache() {
        install -Dm644 "$neoformArtifacts/minecraft_launcher_manifest.json" "$1/caches/minecraft/launcher_metadata.json"
        install -Dm644 "$neoformArtifacts/minecraft_${buildMinecraftVersion}_version_manifest.json" "$1/caches/minecraft/versions/${buildMinecraftVersion}/metadata.json"
        install -Dm644 "$neoformArtifacts/minecraft_${buildMinecraftVersion}_client.jar" "$1/caches/minecraft/versions/${buildMinecraftVersion}/client.jar"
        install -Dm644 "$neoformArtifacts/minecraft_${buildMinecraftVersion}_server.jar" "$1/caches/minecraft/versions/${buildMinecraftVersion}/server.jar"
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
)
