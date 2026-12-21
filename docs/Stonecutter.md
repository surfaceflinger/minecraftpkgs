# Building Stonecutter targets offline

Particle Rain, Cosy Critters, BetterGrassify and Animatica Refabricated use
Stonecutter to generate per-MC/per-loader projects from one `src` tree. Building
a single target with Nix needs the source switched to that target and the other
version projects removed.

## Why the direct build fails

- `settings.gradle.kts` creates projects for every MC version and loader. Gradle
  configures all of them, so an old target such as 1.21.1 asks for a Loom cache
  the builder does not have:
  `NoSuchFileException .../fabric-loom/1.21.1/minecraft-client.jar`.
- `./gradlew "Set active project to <target>"` mutates `src/` and
  `stonecutter.gradle.kts`. As a separate manual step it does not fit the
  lock/build workflow; use the merge-task dependency in "Switching inside the
  build" where that Stonecutter version supports it.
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
   git diff > patches/particle-fabric.patch
   ```

   Reset (`git checkout -- .`) and repeat for the next loader. Keep one patch
   per loader; the source transformations differ.

   Tip: to switch `src/` in seconds without configuring Loom or ModDevGradle
   (and without racing other Loom lock runs), temporarily replace the loader
   build scripts (`build.*.gradle.kts` / `common*.gradle`) with minimal
   `plugins { java }` stubs (plus `TemplateBuildLogic.configureStonecutter`
   if used), run `"Set active project to <target>"`, then diff the switched
   `src/` against the unmodified source tree.

4. The package spec applies the patch, builds the target project, pins Gradle
   9.7.0, and moves the tool init to `projectsEvaluated`:

   ```nix
   loaders.fabric = {
     gradle = gradle_9_7;
     gradleInstallFlags = [ ":26.3-fabric:assemble" ];
     patches = [ ./patches/particle-fabric.patch ];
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

## Switching inside the build

Animatica Refabricated (Stonecutter 0.9.8 + ModStitch) switches the target
inside the normal build instead of checking in a switched-source patch:

1. Strip the settings and set the active target in a checked-in patch as above.
2. Append these lines to the central build script:

   ```sh
   echo 'tasks.named("build") { dependsOn("stonecutterMerge") }' >> build.gradle.kts
   echo 'tasks.configureEach { if (!name.startsWith("stonecutter")) mustRunAfter("stonecutterMerge") }' >> build.gradle.kts
   ```

`stonecutterMerge` rewrites `src/`, so every other task must run after it. The
`build` dependency keeps the merge in the graph, and `lock-mod.sh` needs no
change: its `:target:build` invocation pulls the merge task in before
compilation.

Checked-in patches remain the fallback for Stonecutter 0.10 (Particle Rain,
Cosy Critters), where the root tasks trip the gradle2nix init at
`projectsLoaded`.

## BetterGrassify

Stonecutter 0.8.3 with only the `26.3` project registered, so the settings need
no version rewrite. Its Fletching Table plugin resolves Modrinth projects at
configuration time and exposes a `-api` jar that gradle2nix does not lock.
Remove the plugin and replace its lookups with pinned Modrinth maven
coordinates. The mod manifest already lists `bettergrass.mixins.json`, so the
plugin's mixin block is not needed.

## Controlify

Controlify's Gradle build emits a universal jar plus loader-specific
Fabric/NeoForge jars with Stonecutter 0.10-beta.1 and ModStitch multiloader.
Its tag is committed with the 26.4 branch active, so the merge alone is not
enough:

- Write `26.3` to `versions/current` and replace the `CI_SINGLE_BUILD` env
  lookup in `settings.gradle.kts` with `"26.3"` so only that project exists.
- Make `build` depend on `stonecutterMergeAll` and order every non-Stonecutter
  task after it with `mustRunAfter`; that switches the source and keeps the
  lock run's combined invocation valid.
- Build `:26.3:build`; the jar set lands in `versions/26.3/build/libs`.
- The spec runs one common build with the NeoForge builder and exposes
  `prebuilt` wrappers that install only `-fabric.jar` or `-neoforge.jar`.
  Both wrappers share the NeoForge lock and set `lockTarget = commonBuild`
  so `lock-mod.sh` regenerates that lock.

Leave `dep.fapi` at the upstream `0.161.0+26.3`: 0.166.2 changed
`HudElementRegistry` and `ScreenEvents`, and this source targets the older API.
The `fabric.mod.json` range accepts newer Fabric API at runtime.

## Cubes Without Borders

Cubes uses Stonecutter 0.10-beta.1 with a custom `omni-loom` plugin and builds
one universal jar for all loaders:

- Strip `stonecutter.properties.toml` to the `26.3` section and force
  `isRelease = true` so the version stays `5.0.0+26.3` instead of the
  snapshot bump.
- Drop the Adoptium toolchain vendor pin; Nix's JDK reports a different
  vendor.
- The gradle2nix archive block realizes Stonecutter's root project before
  its flags exist (`Flags for ':' are not initialized`). Delete that block
  from the init and set `isPreserveFileTimestamps`/`isReproducibleFileOrder`
  on the project's Jar tasks instead.
- Build `:26.3:build`; both loaders are `prebuilt` wrappers over the one
  common build, with `lockTarget = commonBuild`.

## Files

- `packages/mods/particle-rain/patches/particle-fabric.patch` and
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
