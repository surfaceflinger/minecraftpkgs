{
  lib,
  fetchFromGitHub,
  gradle_9,
  gradleJdk21,
  gradleJdk25,
  buildGradlePackage,
  neoformArtifacts,
}:

let
  version = "26.3.0.119";
in
buildGradlePackage {
  pname = "neoforge";
  inherit version;

  src = fetchFromGitHub {
    owner = "neoforged";
    repo = "NeoForge";
    rev = "4dfee609dfebecf1200c29d5ef34674714955fb4"; # 26.3.0.119: NeoForge source
    hash = "sha256-q85t8UyxkuPwhL1zVU67v35fE83avXOm32CFeVPoYaQ=";
  };

  lockFile = ./gradle.lock;

  gradle = gradle_9;
  buildJdk = gradleJdk25;

  gradleFlags = [
    "-Pversion=${version}"
    "-Porg.gradle.java.installations.paths=${gradleJdk21},${gradleJdk25}"
    "-Porg.gradle.java.installations.auto-detect=false"
    "-PneoForge.neoFormRuntime.launcherManifestUrl=file://${neoformArtifacts}/minecraft_launcher_manifest.json"
    "--offline"
    # NeoForge enables the configuration cache; it caches toolchain failures
    # and breaks locking when the JDK set changes.
    "--no-configuration-cache"
  ];

  # buildSrc is also resolved standalone when locking, where gradle.parent is
  # null; pin the versions it would otherwise read from the parent settings.
  postPatch = ''
    sed -i \
      -e "s/gradle\.parent\.ext\.moddevgradle_plugin_version/'2.0.148'/" \
      -e "s/gradle\.parent\.ext\.minecraft_version/'26.3'/" \
      -e "s/gradle\.parent\.ext\.diffpatch_version/'2.1.0.43'/" \
      -e "s/gradle\.parent\.ext\.asm_version/'9.11'/" \
      buildSrc/build.gradle
  '';

  inherit neoformArtifacts;
  postConfigure = ''
    mkdir -p "$GRADLE_USER_HOME/caches/neoformruntime"
    cp -rL "$neoformArtifacts" "$GRADLE_USER_HOME/caches/neoformruntime/artifacts"
    chmod -R u+w "$GRADLE_USER_HOME/caches/neoformruntime"
  '';

  gradleBuildFlags = [ ":neoforge:setup" ];
  gradleInstallFlags = [ ":neoforge:universalJar" ];

  postInstall = ''
    mkdir -p $out/share/java
    find projects/neoforge/build/libs -name "*-universal.jar" -exec cp {} $out/share/java/ \;
  '';

  meta = with lib; {
    description = "NeoForge mod loader, built from source";
    homepage = "https://neoforged.net";
    license = licenses.lgpl21Only;
    platforms = platforms.all;
  };
}
