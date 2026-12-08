{
  lib,
  buildGradlePackage,
  callPackage,
  jdk25,
  gradle_9,
}:

{
  pname,
  version,
  src,
  lockFile,
  minecraftVersion,
  fabricApiVersion ? null,
  buildJdk ? jdk25,
  gradle ? gradle_9,
  gradleInstallFlags ? [ "assemble" ],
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
    postInstall
    postPatch
    ;

  gradleFlags = [ "--offline" ] ++ gradleFlags;

  loomDependencies = callPackage ./caches.nix { } { inherit minecraftVersion fabricApiVersion; };
  postConfigure = ''
    mkdir -p "$GRADLE_USER_HOME/caches"
    cp -r "$loomDependencies" "$GRADLE_USER_HOME/caches/fabric-loom"
    chmod -R u+w "$GRADLE_USER_HOME/caches/fabric-loom"
  '';
}
