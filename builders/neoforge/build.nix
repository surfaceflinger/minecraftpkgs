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
  src,
  lockFile,
  minecraftVersion,
  withLoomCache ? false,
  fabricApiVersion ? null,
  buildJdk ? gradleJdk25,
  gradle ? gradle_9,
  gradleBuildFlags ? [ ],
  gradleInstallFlags ? [ "assemble" ],
  gradleFlags ? [ ],
  overrides ? { },
  postPatch ? "",
  postInstall ? ''
    mkdir -p $out/share/java
    cp build/libs/*.jar $out/share/java/
  '',
}:

let
  neoformArtifacts = callPackage ./caches.nix { inherit minecraftVersion; };
  loomDependencies =
    if withLoomCache then
      callPackage ../fabric/caches.nix { } { inherit minecraftVersion fabricApiVersion; }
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
    postPatch
    postInstall
    neoformArtifacts
    loomDependencies
    overrides
    ;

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
  + lib.optionalString (loomDependencies != null) ''
    cp -r "$loomDependencies" "$GRADLE_USER_HOME/caches/fabric-loom"
    chmod -R u+w "$GRADLE_USER_HOME/caches/fabric-loom"
  '';
}
