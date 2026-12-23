# CreativeCore / AmbientSounds source layout

The `CreativeMD/AmbientSounds` and `CreativeMD/CreativeCore` repos are
subprojects of CreativeMD's public parent harness repositories:

- Fabric: `CreativeMD/FabricMods` (`26.x` branch, rev `ba12f706ba` for 26.3)
- NeoForge: `CreativeMD/ForgeMods` (`26.x` branch, rev `45aee1e791` for 26.3)

Both parent commits pin the same 26.3 submodule revisions (`AmbientSounds`
`6.3.11` at `e4c8c2df10`, `CreativeCore` `2.14.25` at `380212c0ee`).
Each package's `default.nix` combines the parent checkout with a fresh
`CreativeCore` checkout (and for AmbientSounds, `AmbientSounds` too) into a
merged source tree. Both builds strip unrelated subprojects from
`settings.gradle`.

For NeoForge, `ForgeMods/buildSrc/` has no `build.gradle`, so `postPatch`
touches `buildSrc/build.gradle` so `gradle2nix` treats it as a valid Gradle
project when resolving buildSrc artifacts.
