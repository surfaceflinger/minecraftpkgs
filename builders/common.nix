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
      excludeArgs = lib.concatMapStringsSep " " (p: "-not -name ${lib.escapeShellArg p}") excludes;
    in
    ''
      mkdir -p $out/share/java
      find ${lib.escapeShellArg jarDir} -maxdepth 1 -name '*.jar' ${excludeArgs} -exec cp -t "$out/share/java" {} +
    '';

  copyLoom = dir: ''
    mkdir -p "$GRADLE_USER_HOME/caches"
    cp -rL "$loomDependencies" "$GRADLE_USER_HOME/caches/${dir}"
    chmod -R u+w "$GRADLE_USER_HOME/caches/${dir}"
  '';

  copyLoomCache = copyLoom "fabric-loom";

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
      loomDependencies ? (
        if withLoomCache then caches.fabric { minecraftVersion = buildMinecraftVersion; } else null
      ),
      buildJdk,
      gradle,
      gradleBuildFlags ? [ ],
      gradleInstallFlags ? [ "assemble" ],
      enableParallelInstalling ? true,
      gradleFlags ? [ ],
      overrides ? { },
      patches ? [ ],
      postPatch ? "",
      postConfigure ? "",
      postConfigureExtra ? "",
      jarDir ? "build/libs",
      excludeJars ? [ ],
      licenseFiles ? [ ],
      normalizeJars ? false,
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
          ;
        postInstall = postInstall + ''
          (
            shopt -s failglob
            for jar in "$out"/share/java/*.jar; do
              [ -s "$jar" ] && [ -f "$jar" ] || { echo "missing or empty mod jar: $jar" >&2; exit 1; }
              ${lib.optionalString (licenseFiles != [ ]) ''
                # Reproducibility: pin the zip timestamp when injecting source license files.
                ${buildJdk}/bin/jar --update --date=1980-02-01T00:00:00Z --file "$jar" ${lib.escapeShellArgs licenseFiles}
              ''}
            done
            ${lib.optionalString normalizeJars ''
              # Reproducibility: normalize jar entry order, timestamps, and manifest build timestamps.
              ${buildJdk}/bin/java ${../lib/helpers/NormalizeJar.java} "$out"/share/java/*.jar
            ''}
          )
        '';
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
      // lib.optionalAttrs withNeoFormCache {
        # Tell ModDevGradle to skip decompiling/recompiling Minecraft (Vineflower OOMs in its 4 GiB heap on 32-core hosts).
        CI = "true";
      }
      // lib.optionalAttrs (loomDependencies != null) { inherit loomDependencies; }
      // lib.optionalAttrs (neoformArtifacts != null) { inherit neoformArtifacts; }
      // lib.optionalAttrs (gradleBuildFlags != [ ]) { inherit gradleBuildFlags; }
      // lib.optionalAttrs (!enableParallelInstalling) { inherit enableParallelInstalling; }
      // lib.optionalAttrs (overrides != { }) { inherit overrides; }
      // lib.optionalAttrs (patches != [ ]) { inherit patches; }
    );
in
{
  seedArchitecturyProject = rev: ''
    # Reproducibility: Architectury embeds a random project ID in generated PlatformMethods class names.
    mkdir -p common/.gradle/architectury-cache
    printf %s ${rev} > common/.gradle/architectury-cache/projectID
  '';

  inherit
    toolchainFlags
    copyLoom
    copyLoomCache
    copyNeoFormCache
    mkModBuild
    ;
}
