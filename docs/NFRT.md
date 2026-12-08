# NFRT offline launcher manifest

## Problem

NeoFormRuntime (`net.neoforged:neoform-runtime`) downloads
`https://launchermeta.mojang.com/mc/game/version_manifest_v2.json` before it can
resolve a Minecraft version. The CLI accepts `--launcher-meta-uri` to replace
that URL, and ModDevGradle forwards `-PneoForge.neoFormRuntime.launcherManifestUrl`
to it. Both `builders/fabric/build.nix` and `builders/neoforge/build.nix` pass
that property.

`org.relativitymc.neo-loom` (used by ScalableLux's NeoForge port) invokes NFRT
with `--home-dir`, `--work-dir`, `--artifact-manifest`, `--neoforge` and
`--write-result`, but no `--launcher-meta-uri`. NFRT therefore always tries the
network, even when `builders/neoforge/caches.nix` already contains
`minecraft_launcher_manifest.json`. In the Nix sandbox this fails with:

```
Node action for downloadManifest failed
Caused by: java.nio.channels.UnresolvedAddressException
```

The file cache does not help: `ArtifactManager.getLauncherManifest` uses a
`DownloadSpec` without a checksum, so `DownloadManager.download` does not skip
the download when the file already exists.

## Current implementation

The workaround lives entirely in the ScalableLux package. The NeoForge builder
only has a generic `overrides` pass-through.

### Files

- `packages/mods/scalablelux/nfrt-overrides.nix`: NFRT version and sources hash,
  and the `buildGradlePackage` override.
- `packages/mods/scalablelux/nfrt-offline.nix`: recompiles NFRT's `Main` with a
  `file://` default manifest URL.
- `packages/mods/scalablelux/default.nix`: one line,
  `overrides = callPackage ./nfrt-overrides.nix { };`
- `builders/neoforge/build.nix`: `overrides ? { }`, passed to
  `buildGradlePackage`.

### How it works

`nfrt-overrides.nix`:

```nix
{
  callPackage,
  gradleJdk25,
}:

let
  # Keep in sync with the neoform-runtime entry in locks/neoforge-26_3.lock.
  version = "2.0.18";
  sourcesHash = "sha256-wWiwVAplClkBZ+KWshhFUiaGuwIy6OOSErm0r1QR/mU=";
in
{
  "net.neoforged:neoform-runtime:${version}"."neoform-runtime-${version}-all.jar" =
    src:
    callPackage ./nfrt-offline.nix { jdk = gradleJdk25; } {
      inherit src sourcesHash version;
      launcherManifest = callPackage ../../../builders/neoforge/caches.nix {
        minecraftVersion = "26.3";
      };
    };
}
```

`buildGradlePackage` passes `overrides` to `buildMavenRepo`. The key is
`group:module:version`, the nested key is the artifact filename, and the value
is a function that receives the originally fetched artifact. Here the original
NFRT `-all.jar` is replaced with a copy whose `Main.class` has the cached
manifest as its default URL.

`nfrt-offline.nix`:

```nix
{
  fetchurl,
  jdk,
  runCommand,
}:

{
  launcherManifest,
  sourcesHash,
  src,
  version,
}:

let
  sources = fetchurl {
    url = "https://maven.neoforged.net/releases/net/neoforged/neoform-runtime/${version}/neoform-runtime-${version}-sources.jar";
    hash = sourcesHash;
  };
in
runCommand "neoform-runtime-${version}-offline.jar" { nativeBuildInputs = [ jdk ]; } ''
  mkdir -p src classes
  (cd src && jar xf ${sources} net/neoforged/neoform/runtime/cli/Main.java)

  sed -i \
    -e '/import org.jetbrains.annotations.Nullable;/d' \
    -e 's/@Nullable//g' \
    -e "s|https://launchermeta.mojang.com/mc/game/version_manifest_v2.json|file://${launcherManifest}/minecraft_launcher_manifest.json|" \
    src/net/neoforged/neoform/runtime/cli/Main.java

  javac --release 21 -cp ${src} -d classes src/net/neoforged/neoform/runtime/cli/Main.java

  cp ${src} $out
  chmod u+w $out
  (cd classes && find . -name '*.class' -printf '%P\n' | xargs jar uf $out)
''
```

Notes:

- `sourcesHash` is for the NFRT **sources** jar, not the `-all.jar` in the lock.
- `--release 21` matches NFRT 2.0.18's class file version. The NFRT process runs
  on the Minecraft Java version, but matching the original bytecode avoids
  surprises if the toolchain resolves older.
- `org.jetbrains.annotations.Nullable` is stripped because the NFRT all-jar does
  not contain the annotations at compile time.
- The `sed` changes the default value only. A command line
  `--launcher-meta-uri` would still take precedence.
- `launcherManifest` is the same `builders/neoforge/caches.nix` derivation that
  the builder copies to `$GRADLE_USER_HOME/caches/neoformruntime/artifacts`.

## Maintenance

When neo-loom bumps NFRT:

1. Find the new version in the lock:

   ```sh
   jq -r 'keys[] | select(startswith("net.neoforged:neoform-runtime:"))' \
     packages/mods/scalablelux/locks/neoforge-26_3.lock
   ```

2. Fetch the sources jar hash:

   ```sh
   nix store prefetch-file --json \
     "https://maven.neoforged.net/releases/net/neoforged/neoform-runtime/<version>/neoform-runtime-<version>-sources.jar"
   ```

3. Update `version` and `sourcesHash` in `nfrt-overrides.nix`.

The lock stays the source of truth for the actual artifact. If the override key
does not match, the offline build fails at the manifest download with the
original network error. Checking the patched class directly is also quick:

```sh
javap -c -constants -cp <patched-all.jar> net.neoforged.neoform.runtime.cli.Main |
  grep 'file:/'
```

## Previous generalized implementation

The first version derived the NFRT version and artifact filename from the lock,
and kept a version to sources-hash map in the helper. It was replaced by the
simpler constants because there is only one NFRT version and one package using
the override. Keep it here if automatic version discovery or multiple NFRT
versions become useful.

`nfrt-overrides.nix`:

```nix
{
  callPackage,
  gradleJdk25,
  lib,
}:

let
  lockFile = ./locks/neoforge-26_3.lock;
  lock =
    if builtins.pathExists lockFile then
      builtins.fromJSON (builtins.readFile lockFile)
    else
      { };
  nfrtId = lib.findFirst (lib.hasPrefix "net.neoforged:neoform-runtime:") null (builtins.attrNames lock);
  version = if nfrtId == null then null else lib.removePrefix "net.neoforged:neoform-runtime:" nfrtId;
  allJar =
    if nfrtId == null then
      null
    else
      lib.findFirst (lib.hasSuffix "-all.jar") null (builtins.attrNames lock.${nfrtId});
in
if nfrtId == null then
  { }
else if allJar == null then
  throw "No neoform-runtime -all.jar in ${toString lockFile}"
else
  {
    ${nfrtId}.${allJar} =
      src:
      callPackage ./nfrt-offline.nix { jdk = gradleJdk25; } {
        inherit src version;
        launcherManifest = callPackage ../../../builders/neoforge/caches.nix {
          minecraftVersion = "26.3";
        };
      };
  }
```

`nfrt-offline.nix` (helper part only):

```nix
{
  fetchurl,
  jdk,
  runCommand,
}:

{
  launcherManifest,
  src,
  version,
}:

let
  sourcesHashes = {
    "2.0.18" = "sha256-wWiwVAplClkBZ+KWshhFUiaGuwIy6OOSErm0r1QR/mU=";
  };
  sources = fetchurl {
    url = "https://maven.neoforged.net/releases/net/neoforged/neoform-runtime/${version}/neoform-runtime-${version}-sources.jar";
    hash = sourcesHashes.${version} or (throw "Add the neoform-runtime ${version} sources hash to packages/mods/scalablelux/nfrt-offline.nix");
  };
in
# same runCommand as the current implementation
```

The rest of the helper was identical.

## Alternatives

- If neo-loom starts forwarding a launcher manifest URL, set the Gradle property
  like the MDG path does and delete both package files.
- For MDG-based mods (`ferrite-core`, `mixintrace-reborn`, the NeoForge loader)
  nothing is needed: `builders/neoforge/build.nix` already passes
  `-PneoForge.neoFormRuntime.launcherManifestUrl=...`.
- Patching NFRT by bytecode or a Java agent was rejected as more fragile than
  recompiling one class.
