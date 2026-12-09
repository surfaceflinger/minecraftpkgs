# NeoGradle 7 userdev offline cache

`net.neoforged.gradle.userdev` 7.1 keeps its own Minecraft cache outside
Gradle's dependency cache. Offline builds fail with:

```
Could not find the file: .../caches/minecraft/launcher_metadata.json and we are offline.
```

The cache needs four files in two places:

- `$GRADLE_USER_HOME/caches/minecraft/launcher_metadata.json` (Mojang version manifest)
- `$GRADLE_USER_HOME/caches/minecraft/versions/<mc>/metadata.json` (per-version JSON)
- `$GRADLE_USER_HOME/caches/minecraft/versions/<mc>/client.jar`
- `$GRADLE_USER_HOME/caches/minecraft/versions/<mc>/server.jar`

The same four files must also exist under each project's
`.gradle/caches/minecraft`, because the `cacheVersionManifest*` and
`cacheVersionExecutable*` tasks use the project cache.

The executable tasks always download, even when the jar is already present, so
the builder installs `$GRADLE_USER_HOME/init.d/offline-minecraft-cache.gradle`
to disable `cacheVersionExecutable*` during the offline build. The files come
from `builders/neoforge/caches.nix` (`neoformArtifacts`), which already fetches
them from the pinned Mojang manifest.

Enable this with `withNeoGradleCache = true` in the NeoForge loader config. It is
opt-in: MDG/NFRT mods (most NeoForge ports) do not need it and would only pay for
copying the client/server jars. First used by No Chat Reports and No Chat
Restrictions (NeoGradle 7.1.39, NeoForge 26.3.0.x).
