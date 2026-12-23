# Open debt / future work

Completed items have been removed. Only remaining open work is listed here.

## CleanroomMC (1.12.2)

Target: CleanroomGradle (`CleanroomModTemplate`, Gradle 9.8.1).

- [ ] Lock run against the template (JDK 17+/21) — stub `tokens.properties` with dummies first.
- [ ] Run a normal build once and inspect caches — determine whether CleanroomGradle routes MC/MCP/SRG through Maven (covered by `gradle.lock`) or custom downloads (needs a cache layer like Loom).
- [ ] If custom downloads exist, add `builders/cleanroom/caches.nix` + hook.
- [ ] Pin `buildJdk` (Gradle 9 needs JDK 17+ to run; mods target Java 8 bytecode).
- [ ] Sandboxed offline `nix build` of the template, then one real 1.12.2 mod.
- [ ] Test matrix across 1.8.9 Ornithe, 1.12.2 Cleanroom, and 26.3 Fabric all green.

## Optional loaders

- [ ] `packages/loaders/quilt-loader/`
- [ ] Forge loader package (prebuilt fat jar via `fetchurl`)

## Prism offline first launch

`tests/prism.nix` verifies loader bundling, `instance.cfg`, and NeoForge installation/FML library discovery, but Prism still needs its normal Minecraft libraries to launch offline from an empty cache.

- [ ] Bundle remaining client libraries, Minecraft client jar, asset index, asset objects, and natives.
- [ ] Verify first launch in Prism with an empty cache and no network.
