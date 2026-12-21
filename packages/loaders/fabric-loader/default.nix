{
  lib,
  fetchFromGitHub,
  jdk8,
  buildGradlePackage,
  builderHelpers,
  caches,
}:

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

  meta = {
    description = "Mod loader for Fabric mods";
    homepage = "https://fabricmc.net";
    license = lib.licenses.asl20;
    platforms = lib.platforms.all;
  };
}
