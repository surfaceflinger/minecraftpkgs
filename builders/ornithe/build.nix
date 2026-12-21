{
  builderHelpers,
  caches,
  jdk17,
  gradle_7,
}:

{ minecraftVersion, ... }@args:

builderHelpers.mkModBuild (
  {
    buildJdk = jdk17;
    gradle = gradle_7;
    gradleInstallFlags = [ "build" ];
    loomDependencies = caches.ornithe { inherit minecraftVersion; };
    postConfigure = builderHelpers.copyLoom "ornithe-loom" true;
  }
  // args
)
