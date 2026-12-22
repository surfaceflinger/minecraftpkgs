{
  lib,
  fetchFromGitHub,
  fetchurl,
  unzip,
  gradle_9,
  gradleJdk25,
  buildGradlePackage,
  builderHelpers,
  caches,
}:

let
  version = "26.3.0.119";
  neoformArtifacts = caches.neoforge { };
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

  passthru.installertoolsJar =
    let
      lock = lib.importJSON ./gradle.lock;
      key = builtins.head (
        lib.filter (k: lib.hasPrefix "net.neoforged.installertools:installertools:" k) (
          builtins.attrNames lock
        )
      );
      jarName = builtins.head (lib.filter (n: lib.hasSuffix ".jar" n) (builtins.attrNames lock.${key}));
    in
    fetchurl lock.${key}.${jarName};

  gradleFlags = [
    "-Pversion=${version}"
  ]
  ++ builderHelpers.toolchainFlags
  ++ [
    "-PneoForge.neoFormRuntime.launcherManifestUrl=file://${neoformArtifacts}/minecraft_launcher_manifest.json"
    "--offline"
    # NeoForge enables the configuration cache; it caches toolchain failures
    # and breaks locking when the JDK set changes.
    "--no-configuration-cache"
  ];

  patches = [ ./patches/offline-library-collector.patch ];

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
  postConfigure = builderHelpers.copyNeoFormCache;

  gradleBuildFlags = [ ":neoforge:setup" ];
  gradleInstallFlags = [
    ":neoforge:universalJar"
    ":neoforge:installerJar"
  ];

  nativeBuildInputs = [ unzip ];

  postInstall = ''
    mkdir -p $out/share/java
    find projects/neoforge/build/libs \( -name "*-universal.jar" -o -name "*-installer.jar" \) -exec cp {} $out/share/java/ \;
    unzip -p $out/share/java/neoforge-${version}-installer.jar version.json > $out/share/java/version.json
  '';

  meta = {
    description = "NeoForge mod loader, built from source";
    homepage = "https://neoforged.net";
    license = lib.licenses.lgpl21Only;
    platforms = lib.platforms.all;
  };
}
