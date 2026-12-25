# Architectury / multiloader builds

Better Advancements and Better Clouds use multi-loader Gradle layouts.

## Better Advancements

- Source is `master`; there is no 26.3 tag. The version is
  `${specificationVersion}.${GITHUB_RUN_NUMBER}`; pin the build number to
  `81` to reproduce `0.6.0.81`.
- Strip the settings `include` pairs per loader. Match the full pair
  (`"ForgeApi", "Forge"`), not `ForgeApi`: the substring also matches
  `NeoForgeApi` and removes the NeoForge project.
- Build `:Fabric:shadowJar` and `:NeoForge:shadowJar`; jars land in the root
  `output` directory.
- Fabric uses the Loom cache; NeoForge uses Architectury Loom with
  `withLoomCache` and the NFRT cache. Both use `gradle_9_7`.

## Better Clouds

- Tag `v1.15.2`. The NeoForge patch omits `betterclouds.optional.mixins.json`,
  which is absent from this release.
- The root publish graph references both `:fabric` and `:neoforge`, so both
  projects must stay included. Do not strip one.
- Build `:fabric:build` and `:neoforge:build`; jars land in each module's
  `build/libs`.
- Both builds set `withLoomCache` and `withNeoFormCache` in `common` because
  the root Gradle configuration evaluates both Fabric Loom and NeoForge MDG
  projects regardless of which loader is being built.
- Both use `gradle_9_7`.
