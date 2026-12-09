# Building Stonecutter targets offline

Particle Rain and Cosy Critters use Stonecutter to generate per-MC/per-loader
projects from one `src` tree. Building a single target with Nix needs the source
switched to that target and the other version projects removed.

## Why the direct build fails

- `settings.gradle.kts` creates projects for every MC version and loader. Gradle
  configures all of them, so an old target such as 1.21.1 asks for a Loom cache
  the builder does not have:
  `NoSuchFileException .../fabric-loom/1.21.1/minecraft-client.jar`.
- `./gradlew "Set active project to <target>"` mutates `src/` and
  `stonecutter.gradle.kts`. It cannot run as part of the normal lock or build
  steps.
- The gradle2nix reproducibility init runs at `gradle.projectsLoaded` and
  realizes Stonecutter's root tasks before their flags are initialized:
  `Flags for ':' are not initialized`.
- The sandbox Gradle must match the lock's Gradle. Gradle 9.9.x pulls Kotlin
  DSL 2.4.x into the buildscript classpath; a 9.7.0 lock has no such artifact,
  so the offline build fails resolving `kotlin-stdlib`.

## Procedure

1. Clone the upstream tag outside the repo and identify the target, e.g.
   `26.3-fabric` or `26.3-neoforge`.

2. Strip `settings.gradle.kts` to that target. Delete every `mc(...)` call
   except the target MC, remove the other loader from the target line, set
   `vcsVersion`, and set the active project:

   ```sh
   sed -i '/mc("/{/mc("<mc>"/!d}' settings.gradle.kts
   sed -i 's/mc("<mc>", *"fabric", "neoforge")/mc("<mc>", "fabric")/' settings.gradle.kts
   sed -i 's/stonecutter active "<default>"/stonecutter active "<mc>-fabric"/' stonecutter.gradle.kts
   sed -i 's/vcsVersion = "<default>"/vcsVersion = "<mc>-fabric"/' settings.gradle.kts
   ```

3. Switch once with the project's JDK, then build the target separately:

   ```sh
   JAVA_HOME=<jdk25> ./gradlew --no-daemon "Set active project to <mc>-fabric"
   JAVA_HOME=<jdk25> ./gradlew --no-daemon :<mc>-fabric:assemble
   ```

   The switch changes `src/`, `stonecutter.gradle.kts` and `settings.gradle.kts`.
   Capture that as a patch and check it into the package:

   ```sh
   git diff > particle-fabric.patch
   ```

   Reset (`git checkout -- .`) and repeat for the next loader. Keep one patch
   per loader; the source transformations differ.

4. The package spec applies the patch, builds the target project, pins Gradle
   9.7.0, and moves the tool init to `projectsEvaluated`:

   ```nix
   loaders.fabric = {
     gradle = gradle_9_7;
     gradleInstallFlags = [ ":26.3-fabric:assemble" ];
     postPatch = ''
       patch -p1 < ${./particle-fabric.patch}
     '';
     postConfigureExtra = ''
       if [ -f stonecutter.gradle.kts ]; then
         for f in "$GRADLE_USER_HOME"/init.d/*-init.gradle; do
           sed -i 's/gradle.projectsLoaded {/gradle.projectsEvaluated {/' "$f"
         done
       fi
     '';
     postInstall = ''
       mkdir -p $out/share/java
       find versions/26.3-fabric/build/libs -maxdepth 1 -name '*.jar' -not -name '*-sources.jar' -not -name '*-javadoc.jar' -not -name '*-raw.jar' -exec cp {} $out/share/java/ \;
     '';
   };
   ```

   `postConfigureExtra` is a generic builder hook. The init rewrite is needed
   only for Stonecutter projects.

5. If the build uses a different Fabric API version, patch
   `stonecutter.properties.toml` after applying the source patch rather than
   adding another Loom cache entry.

6. Lock with the pinned wrapper and build:

   ```sh
   ./scripts/lock-mod.sh particle-rain 26.3 fabric --gradle-wrapper 9.7.0
   nix build .#particle-rain-fabric-26_3
   ```

## Files

- `packages/mods/particle-rain/particle-fabric.patch` and
  `particle-neoforge.patch`: switched source for each loader.
- `packages/devel/gradle_9_7`: Gradle 9.7.0 for Stonecutter 0.10 projects.
- `builders/fabric/build.nix` and `builders/neoforge/build.nix`: the
  `postConfigureExtra` hook.

Cosy Critters uses the same procedure. Upstream only defines `26.2-fabric`;
the package renames that target to `26.3-fabric`, updates
`stonecutter.properties.toml` to 26.3 and Fabric API `0.166.2+26.3`, and fixes
two 26.3 API changes: `ConfirmLinkScreen` now takes a `URI`, and
`Util.getPlatform().openUri` was removed. The resulting
`cosycritters-0.3.3+26.3-fabric.jar` is built from source.
