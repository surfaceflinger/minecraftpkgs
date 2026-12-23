{
  lib,
  fetchFromGitHub,
  gradle_9,
  gradleJdk25,
  buildGradlePackage,
  builderHelpers,
  caches,
}:

let
  version = "26.3.0.119";
  minecraftVersion = "26.3";
  neoformArtifacts = caches.neoforge { inherit minecraftVersion; };
in
buildGradlePackage {
  pname = "neoforge";
  inherit version;
  passthru = { inherit minecraftVersion; };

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
  ]
  ++ builderHelpers.toolchainFlags
  ++ [
    "-PneoForge.neoFormRuntime.launcherManifestUrl=file://${neoformArtifacts}/minecraft_launcher_manifest.json"
    "--offline"
    # NeoForge enables the configuration cache; it caches toolchain failures
    # and breaks locking when the JDK set changes.
    "--no-configuration-cache"
  ];

  patches = [
    ./patches/offline-library-collector.patch
    ./patches/license.patch
    # Reproducibility: pin launcher profile time to SOURCE_DATE_EPOCH and avoid unstable javac temp names.
    ./patches/reproducible-jars.patch
  ];

  # buildSrc is also resolved standalone when locking, where gradle.parent is
  # null; pin the versions it would otherwise read from the parent settings.
  postPatch = ''
    sed -i \
      -e "s/gradle\.parent\.ext\.moddevgradle_plugin_version/'2.0.148'/" \
      -e "s/gradle\.parent\.ext\.minecraft_version/'${minecraftVersion}'/" \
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

  postInstall = ''
    mkdir -p $out/share/java
    cp projects/neoforge/build/libs/neoforge-${version}-{universal,installer}.jar "$out/share/java/"
  '';

  meta = {
    description = "NeoForge mod loader, built from source";
    homepage = "https://neoforged.net";
    license = [
      lib.licenses.lgpl21Only
      lib.licenses.mit # MixinExtras
    ];
    platforms = lib.platforms.all;
  };
}
