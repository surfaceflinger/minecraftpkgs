# CreativeCore / AmbientSounds source layout

The public `CreativeMD/CreativeCore` and `CreativeMD/AmbientSounds` repos are
source subprojects, not standalone builds. Neither repo has a
`settings.gradle`, Gradle wrapper, `buildSrc`, or the parent build script on
`26.x`, `1.21.x`, or `1.21`.

- `AmbientSounds/build.gradle` sets `modProperties`, `modDependencies`,
  `modSides`, applies MDG, and calls `evaluationDependsOn(":CreativeCore")`.
- `CreativeCore/build.gradle` does the same for its own source set.
- The parent build that consumes those variables, generates
  `fabric.mod.json` / `neoforge.mods.toml`, and packages the jars is not
  public.

A synthetic root containing both repos can compile classes, but it does not
produce loadable mod jars. That is why AmbientSounds is packaged from the
official prebuilt jars. Reconstructing the parent harness is a separate
project.
