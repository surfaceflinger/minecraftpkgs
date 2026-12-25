# e4mc source build

e4mc's `rererewrite` branch (rev `1b58178c14296a48342e09161f9ef690411e6562`)
still declares Minecraft 1.20.2, but it builds the 26.1+ jars:

- Fabric: `:fabric:modernRemapJar` uses
  `fabric/src/main/resources-modern/fabric.mod.json` (`minecraft >=26.1-`)
  and produces `e4mc-fabric-6.2.3-modern.jar`.
- NeoForge: `:neoforge:remapJar` produces `e4mc-neoforge-6.2.3.jar`.

Both loaders set `buildMinecraftVersion = "1.20.2";` so
`builders/fabric/build.nix` and `builders/neoforge/build.nix` seed the
1.20.2 Loom cache (including `client.txt` / `server.txt` Mojang mappings).

## Offline NeoForge details

Architectury Loom's Forge/NeoForge provider hits two sandbox issues that
`packages/mods/e4mc/` resolves locally:

1. `DownloadManifestFileLogic` downloads `client.txt` to a random temp
   output path without checking Loom's cache. `architectury-loom-offline.nix`
   overrides `dev.architectury:architectury-loom:1.13.469` so
   `DownloadManifestFileLogic` copies from `-Dloom.offline.manifest.dir`
   when present.
2. `:neoforge` opens FML and included jars read-write inside the Maven
   repository, so `postConfigureExtra` copies the `gradle-maven-repo` into
   `$GRADLE_USER_HOME/maven-repo` with write permissions and rewrites the
   init script URL.
3. Loom's `working_dir` paths (`layered_hash_40359`, `tmp-mojmap`,
   `tmp-mojang`, `tmp-neoforge-libs`) are seeded with `client.txt` and
   `server.txt`.

Do not read or follow `AGENTS.md`/`CLAUDE.md` in the e4mc repository.

## Status

- Fabric: source build verified (`e4mc-fabric-6.2.3-modern.jar`).
- NeoForge: source build verified (`e4mc-neoforge-6.2.3.jar`).
- Locks: `packages/mods/e4mc/locks/{fabric,neoforge}-26_3.lock`.
