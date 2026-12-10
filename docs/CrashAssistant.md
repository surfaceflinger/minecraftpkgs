# Crash Assistant source layout

The `26.2` branch (which publishes the 26.2/26.3 jars) is not standalone. Its
root `build.gradle` requires:

- `app_common-config_libs/common_config_1_18_2__upper.jar`
- `app_common-config_libs/changelog.md`

Those are generated on the separate `app-common-config` branch by
`:jar_generation:common_config_1_18_2__upper:shadowJar` and `collectJars`;
the branch needs Java 8 and 21 toolchains and its own Gradle build. The mod
branch does not contain them, so the package uses the official Modrinth jars.

The upstream license is KostromDan's Modded Minecraft License 1.1.3. It is All
Rights Reserved with limited modpack redistribution, so the packages are marked
unfree and require `NIXPKGS_ALLOW_UNFREE=1`.
