{
  builderHelpers,
  caches,
  jdk25,
  gradle_9,
}:

{ minecraftVersion, oslVersion, ... }@args:

builderHelpers.mkModBuild (
  {
    buildJdk = jdk25;
    gradle = gradle_9;
    loomDependencies = caches.ploceus { inherit minecraftVersion oslVersion; };
    postConfigure = builderHelpers.copyLoomCache;
  }
  // builtins.removeAttrs args [ "oslVersion" ]
)
