{
  lib,
  buildGradlePackage,
  caches,
  gradleJdk21,
  gradleJdk25,
}:

let
  toolchainFlags = [
    "-Porg.gradle.java.installations.paths=${gradleJdk21},${gradleJdk25}"
    "-Porg.gradle.java.installations.auto-detect=false"
  ];

  mkPostInstall =
    {
      jarDir ? "build/libs",
      excludeJars ? [ ],
    }:
    let
      excludes = [
        "*-sources.jar"
        "*-javadoc.jar"
        "*-raw.jar"
      ]
      ++ excludeJars;
      excludeArgs = lib.concatMapStringsSep " " (p: "-not -name '${p}'") excludes;
    in
    ''
      mkdir -p $out/share/java
      find ${jarDir} -maxdepth 1 -name '*.jar' ${excludeArgs} -exec cp {} $out/share/java/ \;
    '';

  copyLoom = dir: deref: ''
    mkdir -p "$GRADLE_USER_HOME/caches"
    cp ${if deref then "-rL" else "-r"} "$loomDependencies" "$GRADLE_USER_HOME/caches/${dir}"
    chmod -R u+w "$GRADLE_USER_HOME/caches/${dir}"
  '';

  copyLoomCache = copyLoom "fabric-loom" false;

  copyNeoFormCache = ''
    mkdir -p "$GRADLE_USER_HOME/caches/neoformruntime"
    cp -rL "$neoformArtifacts" "$GRADLE_USER_HOME/caches/neoformruntime/artifacts"
    chmod -R u+w "$GRADLE_USER_HOME/caches/neoformruntime"
  '';

  stonecutterInit = ''
    for f in "$GRADLE_USER_HOME"/init.d/*-init.gradle; do
      sed -i 's/gradle.projectsLoaded {/gradle.projectsEvaluated {/' "$f"
    done
  '';

  mkEssentialLoomCache =
    {
      versions,
      mappedVersions ? [ ],
    }:
    let
      cacheDirs = map (v: caches.fabric { minecraftVersion = v; }) versions;
    in
    ''
      mkdir -p "$GRADLE_USER_HOME/caches/essential-loom"
      for cache in ${lib.concatStringsSep " " cacheDirs}; do
        cp -r "$cache"/. "$GRADLE_USER_HOME/caches/essential-loom/"
      done
      chmod -R u+w "$GRADLE_USER_HOME/caches/essential-loom"
    ''
    + lib.optionalString (mappedVersions != [ ]) ''
      for entry in ${lib.concatStringsSep " " mappedVersions}; do
        v="''${entry%%:*}"
        hash="''${entry##*:}"
        target="$GRADLE_USER_HOME/caches/essential-loom/$v/layered/working_dir/layered_hash_$hash/mojang"
        mkdir -p "$target"
        cp "$GRADLE_USER_HOME/caches/essential-loom/$v/client.txt" "$GRADLE_USER_HOME/caches/essential-loom/$v/server.txt" "$target/"
        chmod -R u+w "$target"
      done
    '';

  mkModBuild =
    {
      pname,
      version,
      license,
      purpose,
      src,
      lockFile,
      minecraftVersion,
      buildMinecraftVersion ? minecraftVersion,
      withToolchains ? false,
      withLoomCache ? false,
      withNeoFormCache ? false,
      withStonecutter ? false,
      fabricApiVersion ? null,
      loomDependencies ? (
        if withLoomCache then
          caches.fabric {
            inherit fabricApiVersion;
            minecraftVersion = buildMinecraftVersion;
          }
        else
          null
      ),
      buildJdk,
      gradle,
      gradleBuildFlags ? [ ],
      gradleInstallFlags ? [ "assemble" ],
      gradleFlags ? [ ],
      overrides ? { },
      patches ? [ ],
      postPatch ? "",
      postConfigure ? "",
      postConfigureExtra ? "",
      jarDir ? "build/libs",
      excludeJars ? [ ],
      postInstall ? mkPostInstall { inherit jarDir excludeJars; },
    }:
    let
      neoformArtifacts =
        if withNeoFormCache then caches.neoforge { minecraftVersion = buildMinecraftVersion; } else null;
    in
    buildGradlePackage (
      {
        inherit
          pname
          version
          src
          lockFile
          gradleInstallFlags
          buildJdk
          gradle
          postPatch
          postInstall
          ;
        meta = { inherit license purpose; };
        gradleFlags = [
          "--offline"
        ]
        ++ lib.optionals withToolchains toolchainFlags
        ++ lib.optional withNeoFormCache "-PneoForge.neoFormRuntime.launcherManifestUrl=file://${neoformArtifacts}/minecraft_launcher_manifest.json"
        ++ gradleFlags;
        postConfigure =
          lib.optionalString withLoomCache copyLoomCache
          + lib.optionalString withNeoFormCache copyNeoFormCache
          + postConfigure
          + lib.optionalString withStonecutter stonecutterInit
          + postConfigureExtra;
      }
      // lib.optionalAttrs (loomDependencies != null) { inherit loomDependencies; }
      // lib.optionalAttrs (neoformArtifacts != null) { inherit neoformArtifacts; }
      // lib.optionalAttrs (gradleBuildFlags != [ ]) { inherit gradleBuildFlags; }
      // lib.optionalAttrs (overrides != { }) { inherit overrides; }
      // lib.optionalAttrs (patches != [ ]) { inherit patches; }
    );
in
{
  inherit
    toolchainFlags
    mkPostInstall
    copyLoom
    copyLoomCache
    copyNeoFormCache
    stonecutterInit
    mkEssentialLoomCache
    mkModBuild
    ;
}
