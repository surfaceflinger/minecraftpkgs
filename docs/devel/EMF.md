# Entity Model Features source build

Fabric and NeoForge 26.3 build from tag `v3.3.17`. The project uses Essential's
`gg.essential.multi-version` preprocessor, so the 26.3 source is generated from
the 1.21.9 main project through the chain:

```text
1.21.9-fabric -> 1.21.11-fabric -> 26.1-fabric -> 26.2-fabric -> 26.3-fabric
```

All five Fabric projects must stay in `settings.gradle.kts` and
`root.gradle.kts`. The NeoForge target links to its same-version Fabric node,
not to the previous NeoForge node, so only `26.3-neoforge` stays enabled; the
other NeoForge variants are removed. `versions/mainProject` remains
`1.21.9-fabric`.

The shared `patches/common.patch` pins
26.1 and 26.3 Fabric to their final Mojang versions (the tag uses
`26.1-rc-2` and `26.3-pre-3`) so the cache derivations match. The project
property `org.gradle.parallel=false` and `enableParallelInstalling = false`
keep the lock run and the sandbox build serial across projects to avoid
resolution races in the preprocessor.

## Gradle and toolchains

Use `gradle_9_4`: the ReplayMod preprocess plugin resolves another project's
configuration from a task, which Gradle 9.9 rejects. The upstream wrapper is
9.4.0.

The build needs JDK 21 and 25 toolchains:
`-Porg.gradle.java.installations.paths=${gradleJdk21},${gradleJdk25}` with
`auto-detect=false`, and `--no-configuration-cache` so Gradle does not pull
uncached runtime dependencies (`dev-launch-injector`, `fabric-log4j-util`)
during configuration-cache serialization.

`packages/devel/mkGradleJdk.nix` exposes the real `lib/openjdk` home. The remap
plugin passes the toolchain path to IntelliJ's PSI project; without `jmods`
and `lib/jrt-fs.jar` at the JDK root it cannot resolve JDK classes and throws
`ArrayType.<init>` NPEs on any array type. A wrapper that only symlinked the
nixpkgs JDK root hid those files.

## Essential Loom cache

Essential Loom reads `$GRADLE_USER_HOME/caches/essential-loom`, not
`fabric-loom`. Copy the cache derivations for 26.3, 1.21.9, 1.21.11, 26.1 and
26.2 there. The 1.21.9 and 1.21.11 projects use Mojang mappings:
`essential-loom/<version>/layered/working_dir/layered_hash_40545/mojang` must
contain `client.txt` and `server.txt`, or Loom tries to download the version
manifest/mappings offline.

## NeoForge

The NeoForge loader uses the same preprocessor setup plus the NeoForge
builder's `neoformArtifacts` cache for 26.3. Build task:
`:26.3-neoforge:build`.

## Results

```text
versions/26.3-fabric/build/libs/entity_model_features-3.3.17-26.3-fabric.jar
versions/26.3-neoforge/build/libs/entity_model_features-3.3.17-26.3-neoforge.jar
```

Locks: `packages/mods/entity-model-features/locks/fabric-26_3.lock` and
`locks/neoforge-26_3.lock`.
