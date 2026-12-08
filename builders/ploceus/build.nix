{
  buildGradlePackage,
  callPackage,
  jdk25,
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
  oslVersion,
  buildJdk ? jdk25,
  gradle ? gradle_9,
  gradleInstallFlags ? [ "assemble" ],
  gradleFlags ? [ ],
  postPatch ? "",
  postInstall ? ''
    mkdir -p $out/share/java
    find build/libs -maxdepth 1 -name '*.jar' -not -name '*-sources.jar' -not -name '*-javadoc.jar' -not -name '*-raw.jar' -exec cp {} $out/share/java/ \;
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

  meta = { inherit license purpose; };

  gradleFlags = [ "--offline" ] ++ gradleFlags;

  loomDependencies = callPackage ./caches.nix { } { inherit minecraftVersion oslVersion; };
  postConfigure = ''
    mkdir -p "$GRADLE_USER_HOME/caches"
    cp -rL "$loomDependencies" "$GRADLE_USER_HOME/caches/fabric-loom"
    chmod -R u+w "$GRADLE_USER_HOME/caches/fabric-loom"
  '';
}
