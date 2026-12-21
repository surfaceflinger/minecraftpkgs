{
  lib,
  buildGradlePackage,
  callPackage,
  gradleJdk21,
  gradleJdk25,
  gradle_9,
}:

{
  pname,
  version,
  license,
  purpose,
  src,
  lockFile,
  minecraftVersion,
  buildMinecraftVersion ? minecraftVersion,
  withLoomCache ? false,
  withNeoGradleCache ? false,
  fabricApiVersion ? null,
  buildJdk ? gradleJdk25,
  gradle ? gradle_9,
  gradleBuildFlags ? [ ],
  gradleInstallFlags ? [ "assemble" ],
  gradleFlags ? [ ],
  overrides ? { },
  patches ? [ ],
  postPatch ? "",
  postConfigureExtra ? "",
  postInstall ? ''
    mkdir -p $out/share/java
    find build/libs -maxdepth 1 -name '*.jar' -not -name '*-sources.jar' -not -name '*-javadoc.jar' -not -name '*-raw.jar' -exec cp {} $out/share/java/ \;
  '',
}:

let
  neoformArtifacts = callPackage ./caches.nix { minecraftVersion = buildMinecraftVersion; };
  loomDependencies =
    if withLoomCache then
      callPackage ../fabric/caches.nix { } {
        inherit fabricApiVersion;
        minecraftVersion = buildMinecraftVersion;
      }
    else
      null;
in
buildGradlePackage {
  inherit
    pname
    version
    src
    lockFile
    gradleBuildFlags
    gradleInstallFlags
    buildJdk
    gradle
    patches
    postPatch
    postInstall
    neoformArtifacts
    loomDependencies
    overrides
    ;

  meta = { inherit license purpose; };

  gradleFlags = [
    "--offline"
    "-Porg.gradle.java.installations.paths=${gradleJdk21},${gradleJdk25}"
    "-Porg.gradle.java.installations.auto-detect=false"
    "-PneoForge.neoFormRuntime.launcherManifestUrl=file://${neoformArtifacts}/minecraft_launcher_manifest.json"
  ]
  ++ gradleFlags;

  postConfigure = ''
    mkdir -p "$GRADLE_USER_HOME/caches/neoformruntime"
    cp -rL "$neoformArtifacts" "$GRADLE_USER_HOME/caches/neoformruntime/artifacts"
    chmod -R u+w "$GRADLE_USER_HOME/caches/neoformruntime"
  ''
  # NeoGradle's userdev cache always downloads; seed it and skip those tasks offline.
  + lib.optionalString withNeoGradleCache ''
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
  ''
  + lib.optionalString (loomDependencies != null) ''
    cp -r "$loomDependencies" "$GRADLE_USER_HOME/caches/fabric-loom"
    chmod -R u+w "$GRADLE_USER_HOME/caches/fabric-loom"
  ''
  + postConfigureExtra;
}
