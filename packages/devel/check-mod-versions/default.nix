{
  fetchurl,
  jdk25,
  lib,
  loaderPackages,
  neoForgeLock,
  runCommand,
  writeShellScriptBin,
}:

let
  # Reuse pinned jars from packages/loaders/neoforge/gradle.lock; update coords below when bumping NeoForge.
  jar =
    coord:
    fetchurl (
      lib.findSingle (f: lib.hasSuffix ".jar" f.url) null null (builtins.attrValues neoForgeLock.${coord})
    );
  check =
    source: main: deps:
    let
      classpath = lib.concatStringsSep ":" (
        map toString ([ (jar "com.google.code.gson:gson:2.14.0") ] ++ deps)
      );
      classes = runCommand "${baseNameOf source}-classes" { } ''
        ${jdk25}/bin/javac -cp "${classpath}" -d "$out" ${source}
      '';
    in
    writeShellScriptBin "check-mod-versions" ''
      exec ${jdk25}/bin/java -cp "${classes}:${classpath}" ${main}
    '';
  fabric = check ./FabricCheck.java "net.fabricmc.loader.impl.discovery.FabricCheck" [
    "${loaderPackages.fabric-loader}/share/java/*"
    "${loaderPackages.fabric-loader.runtimeLibs}/*"
  ];
  neoforge = check ./NeoForgeCheck.java "NeoForgeCheck" (
    map jar [
      "org.apache.maven:maven-artifact:3.10.0"
      "net.neoforged:JarJarMetadata:0.5.3"
      "net.neoforged:JarJarSelector:0.5.3"
      "com.google.guava:guava:33.6.0-jre"
      "org.slf4j:slf4j-api:2.0.18"
    ]
  );
in
(writeShellScriptBin "check-mod-versions" ''
  case "$1" in
    fabric) exec ${fabric}/bin/check-mod-versions ;;
    neoforge) exec ${neoforge}/bin/check-mod-versions ;;
    *) exit 2 ;;
  esac
'')
// {
  inherit fabric neoforge;
}
