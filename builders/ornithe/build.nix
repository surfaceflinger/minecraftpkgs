{
  lib,
  buildGradlePackage,
  callPackage,
  jdk17,
  gradle_7,
}:

{
  pname,
  version,
  src,
  lockFile,
  minecraftVersion,
  buildJdk ? jdk17,
  gradle ? gradle_7,
  gradleInstallFlags ? [ "build" ],
  gradleFlags ? [ ],
  postPatch ? "",
  postInstall ? ''
    mkdir -p $out/share/java
    cp build/libs/*.jar $out/share/java/
  '',
}:

buildGradlePackage {
  inherit
    pname
    version
    src
    lockFile
    gradleInstallFlags
    buildJdk
    gradle
    postPatch
    postInstall
    ;

  gradleFlags = [ "--offline" ] ++ gradleFlags;

  loomDependencies = callPackage ./caches.nix { } { inherit minecraftVersion; };
  postConfigure = ''
    mkdir -p "$GRADLE_USER_HOME/caches"
    cp -rL "$loomDependencies" "$GRADLE_USER_HOME/caches/ornithe-loom"
    chmod -R u+w "$GRADLE_USER_HOME/caches/ornithe-loom"
  '';
}
