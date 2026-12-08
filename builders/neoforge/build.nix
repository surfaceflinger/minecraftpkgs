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
    find build/libs -maxdepth 1 -name '*.jar' -not -name '*-sources.jar' -not -name '*-javadoc.jar' -not -name '*-raw.jar' -exec cp {} $out/share/java/ \;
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
  + lib.optionalString (loomDependencies != null) ''
    cp -r "$loomDependencies" "$GRADLE_USER_HOME/caches/fabric-loom"
    chmod -R u+w "$GRADLE_USER_HOME/caches/fabric-loom"
  '';
}
