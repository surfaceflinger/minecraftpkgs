{
  buildGradlePackage,
  builderHelpers,
  caches,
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
  jarDir ? "build/libs",
  excludeJars ? [ ],
  postInstall ? builderHelpers.mkPostInstall { inherit jarDir excludeJars; },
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

  loomDependencies = caches.ploceus { inherit minecraftVersion oslVersion; };
  postConfigure = ''
    mkdir -p "$GRADLE_USER_HOME/caches"
    cp -rL "$loomDependencies" "$GRADLE_USER_HOME/caches/fabric-loom"
    chmod -R u+w "$GRADLE_USER_HOME/caches/fabric-loom"
  '';
}
