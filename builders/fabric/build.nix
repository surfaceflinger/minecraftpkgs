{
  lib,
  buildGradlePackage,
  builderHelpers,
  caches,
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
  withStonecutter ? false,
  fabricApiVersion ? null,
  buildJdk ? gradleJdk25,
  gradle ? gradle_9,
  gradleInstallFlags ? [ "assemble" ],
  gradleFlags ? [ ],
  patches ? [ ],
  postPatch ? "",
  postConfigureExtra ? "",
  jarDir ? "build/libs",
  excludeJars ? [ ],
  postInstall ? builderHelpers.mkPostInstall { inherit jarDir excludeJars; },
}:

let
  neoformArtifacts =
    if withNeoFormCache then caches.neoforge { minecraftVersion = buildMinecraftVersion; } else null;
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
  ++ builderHelpers.toolchainFlags
  ++ lib.optional withNeoFormCache "-PneoForge.neoFormRuntime.launcherManifestUrl=file://${neoformArtifacts}/minecraft_launcher_manifest.json"
  ++ gradleFlags;

  loomDependencies = caches.fabric {
    inherit fabricApiVersion;
    minecraftVersion = buildMinecraftVersion;
  };
  postConfigure =
    builderHelpers.copyLoomCache
    + lib.optionalString (neoformArtifacts != null) builderHelpers.copyNeoFormCache
    + lib.optionalString withStonecutter builderHelpers.stonecutterInit
    + postConfigureExtra;
}
