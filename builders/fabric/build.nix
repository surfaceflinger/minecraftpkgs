{
  lib,
  buildGradlePackage,
  callPackage,
  jdk25,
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
  withNeoFormCache ? false,
  fabricApiVersion ? null,
  buildJdk ? if withNeoFormCache then gradleJdk25 else jdk25,
  gradle ? gradle_9,
  gradleInstallFlags ? [ "assemble" ],
  gradleFlags ? [ ],
  patches ? [ ],
  postPatch ? "",
  postConfigureExtra ? "",
  postInstall ? ''
    mkdir -p $out/share/java
    find build/libs -maxdepth 1 -name '*.jar' -not -name '*-sources.jar' -not -name '*-javadoc.jar' -not -name '*-raw.jar' -exec cp {} $out/share/java/ \;
  '',
}:

let
  neoformArtifacts =
    if withNeoFormCache then callPackage ../neoforge/caches.nix { inherit minecraftVersion; } else null;
in
buildGradlePackage {
  inherit
    pname
    version
    src
    lockFile
    gradleInstallFlags
    buildJdk
    gradle
    patches
    postInstall
    postPatch
    neoformArtifacts
    ;

  meta = { inherit license purpose; };

  gradleFlags = [
    "--offline"
  ]
  ++ lib.optionals withNeoFormCache [
    "-Porg.gradle.java.installations.paths=${gradleJdk21},${gradleJdk25}"
    "-Porg.gradle.java.installations.auto-detect=false"
    "-PneoForge.neoFormRuntime.launcherManifestUrl=file://${neoformArtifacts}/minecraft_launcher_manifest.json"
  ]
  ++ gradleFlags;

  loomDependencies = callPackage ./caches.nix { } {
    inherit fabricApiVersion;
    minecraftVersion = buildMinecraftVersion;
  };
  postConfigure = ''
    mkdir -p "$GRADLE_USER_HOME/caches"
    cp -r "$loomDependencies" "$GRADLE_USER_HOME/caches/fabric-loom"
    chmod -R u+w "$GRADLE_USER_HOME/caches/fabric-loom"
  ''
  + lib.optionalString (neoformArtifacts != null) ''
    mkdir -p "$GRADLE_USER_HOME/caches/neoformruntime"
    cp -rL "$neoformArtifacts" "$GRADLE_USER_HOME/caches/neoformruntime/artifacts"
    chmod -R u+w "$GRADLE_USER_HOME/caches/neoformruntime"
  ''
  + postConfigureExtra;
}
