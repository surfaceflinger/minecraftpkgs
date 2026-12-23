{
  lib,
  fetchFromGitHub,
  fetchurl,
  linkFarm,
  jdk8,
  buildGradlePackage,
  builderHelpers,
  caches,
}:

let
  lock = lib.importJSON ./gradle.lock;
  runtimeCoords = [
    "org.ow2.asm:asm:9.10.1"
    "org.ow2.asm:asm-analysis:9.10.1"
    "org.ow2.asm:asm-commons:9.10.1"
    "org.ow2.asm:asm-tree:9.10.1"
    "org.ow2.asm:asm-util:9.10.1"
    "net.fabricmc:sponge-mixin:0.17.5+mixin.0.8.7"
  ];
  runtimeLibs = linkFarm "fabric-loader-runtime-libs-0.20.1" (
    lib.concatMapAttrs (
      _: files: lib.mapAttrs (_: fetchurl) (lib.filterAttrs (n: _: lib.hasSuffix ".jar" n) files)
    ) (lib.getAttrs runtimeCoords lock)
  );
in
buildGradlePackage {
  pname = "fabric-loader";
  version = "0.20.1";

  src = fetchFromGitHub {
    owner = "FabricMC";
    repo = "fabric-loader";
    tag = "0.20.1";
    hash = "sha256-I8nWWRsLtomEYVL+rSPdAL5ZvPiIfpaXt4MGPufvA84=";
  };

  lockFile = ./gradle.lock;

  GITHUB_ACTIONS = "true";

  # :jar is disabled upstream; the deliverable chain is fatJar -> proguardJar -> finalJar.
  gradleInstallFlags = [ ":finalJar" ];

  gradleFlags = [
    "-Porg.gradle.java.installations.paths=${jdk8}"
    "--offline"
  ];

  loomDependencies = caches.fabric { minecraftVersion = "1.20.2"; };
  postConfigure = builderHelpers.copyLoomCache;

  postInstall = ''
    mkdir -p $out/share/java
    cp build/libs/fabric-loader-0.20.1.jar $out/share/java/
  '';

  passthru = { inherit runtimeLibs; };

  meta = {
    description = "Mod loader for Fabric mods";
    homepage = "https://fabricmc.net";
    license = [
      lib.licenses.asl20
      lib.licenses.mit # MixinExtras
      lib.licenses.epl10 # SAT4J also permits LGPL-2.1-or-later.
    ];
    platforms = lib.platforms.all;
  };
}
