{
  lib,
  fetchFromGitHub,
  jdk8,
  buildGradlePackage,
  loomCache,
}:

buildGradlePackage {
  pname = "fabric-loader";
  version = "0.20.1";

  src = fetchFromGitHub {
    owner = "FabricMC";
    repo = "fabric-loader";
    rev = "0.20.1";
    hash = "sha256-I8nWWRsLtomEYVL+rSPdAL5ZvPiIfpaXt4MGPufvA84=";
  };

  lockFile = ./gradle.lock;

  # :jar is disabled upstream; the deliverable chain is fatJar -> proguardJar -> finalJar.
  gradleInstallFlags = [ ":finalJar" ];

  gradleFlags = [
    "-Porg.gradle.java.installations.paths=${jdk8}"
    "--offline"
  ];

  loomDependencies = loomCache;
  postConfigure = ''
    mkdir -p "$GRADLE_USER_HOME/caches"
    cp -r "$loomDependencies" "$GRADLE_USER_HOME/caches/fabric-loom"
    chmod -R u+w "$GRADLE_USER_HOME/caches/fabric-loom"
  '';

  postInstall = ''
    mkdir -p $out/share/java
    cp build/libs/fabric-loader-*.jar $out/share/java/
  '';

  meta = with lib; {
    description = "Mod loader for Fabric mods";
    homepage = "https://fabricmc.net";
    license = licenses.asl20;
    platforms = platforms.all;
  };
}
