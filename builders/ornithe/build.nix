{
  buildGradlePackage,
  builderHelpers,
  caches,
  jdk17,
  gradle_7,
}:

{
  pname,
  version,
  license,
  purpose,
  src,
  lockFile,
  minecraftVersion,
  buildJdk ? jdk17,
  gradle ? gradle_7,
  gradleInstallFlags ? [ "build" ],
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

  loomDependencies = caches.ornithe { inherit minecraftVersion; };
  postConfigure = ''
    mkdir -p "$GRADLE_USER_HOME/caches"
    cp -rL "$loomDependencies" "$GRADLE_USER_HOME/caches/ornithe-loom"
    chmod -R u+w "$GRADLE_USER_HOME/caches/ornithe-loom"
  '';
}
