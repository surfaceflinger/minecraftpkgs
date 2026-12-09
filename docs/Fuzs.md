# Fuzs multiloader convention plugins

Forge Config API Port uses Fuzs's multiloader conventions (`settings.gradle.kts`,
`fuzs.multiloader.*` plugins, `sharedLibs` catalog).

## Pin the shared catalog

`project.libs` names the `fuzs.sharedcatalogs:sharedcatalogs` version. It is
usually `26.3-SNAPSHOT`, which moves. Pin it to the catalog from the release
being packaged so old tags keep building; FCAP 26.3.1's NeoForge range
(`[26.3.0.4,)`) matches `26.3-v4` and `26.3-v5`, which both pin NeoForge
26.3.0.7-beta/FML 12.0.0. Later catalogs move to NeoForge 26.3.0.118/FML
12.0.17, where `ModConfig.Type.SERVER` was renamed to `SYNCED`; FCAP 26.3.1
still calls `SERVER` in its dev-environment setup.

## Settings plugin version

The active line is
`id("fuzs.multiloader.multiloader-convention-plugins-settings") version providers.gradleProperty("project.plugins")`.
Gradle 9.9 rejects a provider there. Replace it with an explicit
`version "1.1-SNAPSHOT"`.

## Temurin toolchain

The conventions request `JvmVendorSpec.ADOPTIUM` (Eclipse Temurin). Gradle probes
`java.vendor` from the JDK; nixpkgs reports `N/A`. Editing the JDK wrapper's
`release` `IMPLEMENTOR` does not help because the probe does not read it. FCAP
ships a package-local init script (passed with `-I toolchain.gradle`) that sets
`java.toolchain.vendor` to `JvmVendorSpec.matching('N/A')` in
`gradle.projectsEvaluated`. Without it Gradle tries to download Temurin and the
offline build fails.

## Modules and caches

`project.platforms` lists the modules to include. Keep `Common`,
`Common-ForgeApi`, `Common-NeoForgeApi` and only the target loader: including
`Forge` in a Fabric or NeoForge build evaluates ForgeGradle.

Fabric builds still set `withNeoFormCache = true` because the two `Common-*Api`
modules run NeoGradle's NeoForm pipeline, even though the final jar is Fabric.

`settings.gradle.kts` includes `build-logic`; the GitHub tarball has it empty.
The convention plugins used by the modules resolve from the Fuzs GitHub maven,
so the submodule does not need to be populated.

The conventions also add `maven.wispforest.io`. FCAP's settings hook filters that
repository out (`content { excludeGroupByRegex(".*") }`) because the mirror can
time out and the other declared repositories carry the build.
