{
  fetchurl,
  jdk,
  runCommand,
}:

{
  launcherManifest,
  sourcesHash,
  src,
  version,
}:

let
  sources = fetchurl {
    url = "https://maven.neoforged.net/releases/net/neoforged/neoform-runtime/${version}/neoform-runtime-${version}-sources.jar";
    hash = sourcesHash;
  };
in
runCommand "neoform-runtime-${version}-offline.jar" { nativeBuildInputs = [ jdk ]; } ''
  mkdir -p src classes
  (cd src && jar xf ${sources} net/neoforged/neoform/runtime/cli/Main.java)

  sed -i \
    -e '/import org.jetbrains.annotations.Nullable;/d' \
    -e 's/@Nullable//g' \
    -e "s|https://launchermeta.mojang.com/mc/game/version_manifest_v2.json|file://${launcherManifest}/minecraft_launcher_manifest.json|" \
    src/net/neoforged/neoform/runtime/cli/Main.java

  javac --release 21 -cp ${src} -d classes src/net/neoforged/neoform/runtime/cli/Main.java

  cp ${src} $out
  chmod u+w $out
  # Reproducibility: sort class entries and pin the zip timestamp when updating the jar.
  (cd classes && find . -name '*.class' -printf '%P\0' | LC_ALL=C sort -z | xargs -0 jar --update --date=1980-02-01T00:00:00Z --file "$out")
''
