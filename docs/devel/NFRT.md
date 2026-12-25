# Offline NeoFormRuntime launcher manifest

NeoFormRuntime (NFRT) needs Mojang's version manifest. For ModDevGradle
builds, [the shared builder](../../builders/common.nix) passes
`-PneoForge.neoFormRuntime.launcherManifestUrl` pointing to
`minecraft_launcher_manifest.json` in the [NeoForge cache](../../builders/neoforge/caches.nix).

ScalableLux uses `org.relativitymc.neo-loom`, which invokes NFRT without
`--launcher-meta-uri`. NFRT requests the default URL even with a populated
cache because the launcher manifest download has no checksum. In a sandbox
the failure looks like this:

```text
Node action for downloadManifest failed
Caused by: java.nio.channels.UnresolvedAddressException
```

## ScalableLux override

[The recipe](../../packages/mods/scalablelux/default.nix) passes an
[artifact override](../../packages/mods/scalablelux/nfrt-overrides.nix) to
`buildGradlePackage`. The Maven coordinate and filename select the locked
NFRT `-all.jar`. [The offline helper](../../packages/mods/scalablelux/nfrt-offline.nix)
recompiles `Main.java` from matching sources with the local `file://` default.
An explicit `--launcher-meta-uri` still takes precedence.

NFRT 2.0.18 targets Java 21. Its all-jar lacks the compile-time `Nullable`
annotation, so the helper strips that annotation and compiles with
`--release 21`. It inserts the classes in sorted order with fixed timestamps.

## Maintenance

1. Check which NFRT version neo-loom resolves:

   ```sh
   jq -r 'keys[] | select(startswith("net.neoforged:neoform-runtime:"))' \
     packages/mods/scalablelux/locks/neoforge-26_3.lock
   ```

2. Prefetch the matching **sources** jar:

   ```sh
   nix store prefetch-file --json \
     "https://maven.neoforged.net/releases/net/neoforged/neoform-runtime/<version>/neoform-runtime-<version>-sources.jar"
   ```

3. Set `version` and `sourcesHash` in `nfrt-overrides.nix` and run
   `nix build --offline .#scalablelux-neoforge-26_3` with the inputs cached.
   A mismatched override key leaves the original download active. Inspect
   the patched artifact with:

   ```sh
   javap -c -constants -cp <patched-all.jar> net.neoforged.neoform.runtime.cli.Main |
     grep 'file:/'
   ```

When neo-loom forwards the manifest URI, remove the two package-local
helpers and the recipe's `overrides` entry.
