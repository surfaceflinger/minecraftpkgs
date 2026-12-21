# Crash Assistant source layout

Crash Assistant builds both Fabric and NeoForge from source in two stages
inside `packages/mods/crash-assistant/default.nix`:

1. `app-common-config` branch (`ac17774c09`, `gradle_8`, JDK 8 + JDK 21
   toolchains, `locks/app-common-config.lock`): strips legacy MC subprojects
   and builds `:jar_generation:common_config_1_18_2__upper:shadowJar` plus
   `changelog.md`.
2. `26.2` branch (`dd39ca5c8d`, `buildMinecraftVersion = "26.2"`): receives
   `common_config_1_18_2__upper.jar` and `changelog.md` under
   `app_common-config_libs/`, bumps Loom to `1.19-SNAPSHOT`, strips Forge
   and the other loader, and builds `:fabric:jar` and `:neoforge_coremod:jar`.

The upstream license is KostromDan's Modded Minecraft License 1.1.3. It is
All Rights Reserved with limited modpack redistribution, so the packages
are marked unfree and require `NIXPKGS_ALLOW_UNFREE=1`.
