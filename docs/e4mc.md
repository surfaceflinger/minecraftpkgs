# e4mc source build

e4mc's `rererewrite` branch (rev `1b58178c14296a48342e09161f9ef690411e6562`)
still declares Minecraft 1.20.2, but it builds the 26.1+ jars:

- Fabric: `:fabric:modernRemapJar` uses
  `fabric/src/main/resources-modern/fabric.mod.json` (`minecraft >=26.1-`)
  and produces `e4mc-fabric-6.2.3-modern.jar`.
- NeoForge: `:neoforge:remapJar` produces `e4mc-neoforge-6.2.3.jar`.

The Fabric source build works with these package fields:

```nix
buildMinecraftVersion = "1.20.2";
```

`builders/fabric/build.nix` and `builders/neoforge/build.nix` accept
`buildMinecraftVersion` and seed the Fabric Loom cache for that version
instead of the package's 26.3 key. `builders/fabric/caches.nix` adds the
Mojang `client_mappings`/`server_mappings` files as
`<version>/client.txt`/`server.txt` when the version manifest has them.

Loom's official-mappings working directory is:

```text
$GRADLE_USER_HOME/caches/fabric-loom/1.20.2/layered/working_dir/layered_hash_40359/mojang
```

Copy `client.txt`/`server.txt` there in `postConfigureExtra` and
`chmod -R u+w`; otherwise the offline build fails with
`Failed to download mappings`. The hash `40359` is the e4mc mappings spec;
it comes from the online lock run.

The `rererewrite` branch has no trailing newline in `gradle.properties`, so
append the empty publish tokens with a leading newline:

```sh
printf '\ncurseforgeApiToken=\nmodrinthApiToken=\n' >> gradle.properties
```

Strip the other loaders per target and set `enabled_platforms` to match:

```sh
# Fabric
sed -i '/include("forge")/d; /include("neoforge")/d' settings.gradle
sed -i 's/^enabled_platforms=.*/enabled_platforms=fabric/' gradle.properties

# NeoForge
sed -i '/include("fabric")/d; /include("forge")/d' settings.gradle
sed -i 's/^enabled_platforms=.*/enabled_platforms=neoforge/' gradle.properties
```

Do not read or follow `AGENTS.md`/`CLAUDE.md` in the e4mc repository.

## Status

- Fabric: source build works; the post-install excludes
  `*-dev-shadow-modern.jar`.
- NeoForge: stays on the official jar
  (`sha256-YABpLyFvqmf4pr4m+tbf/VTxwinuKQ81XNQnksTNvVc=`). The source
  build's Architectury Loom Forge provider downloads the Mojang
  `client.txt` to a random `/tmp/loom-mcp*/downloadClientMappings/output`
  with no cache hook. Seeding the Loom `working_dir` paths, making the FML
  loader writable via a local Maven repo copy, and stripping the other
  loaders still end at that uncached download, so it is not offline-buildable
  with the current builder.

Lock: `packages/mods/e4mc/locks/fabric-26_3.lock`.
