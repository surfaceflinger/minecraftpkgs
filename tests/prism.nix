{
  jdk25,
  jq,
  linkFarm,
  loaderPackages,
  mkModpack,
  mojang,
  runCommand,
  unzip,
}:

let
  loader = loaderPackages.neoforge;
  inherit (loader) minecraftVersion version;

  # Use an icon path containing spaces ("pack icon.png") to make sure spaces don't break shell/Java commands.
  iconWithSpacesDir = linkFarm "prism-icon" {
    "pack icon.png" = "${loader.src}/src/main/resources/neoforge_icon.png";
  };

  pack = mkModpack {
    modules = [
      {
        name = "Prism Test";
        version = "1";
        inherit minecraftVersion;
        loader = "neoforge";
        configManager.enable = false;
        icon = "${iconWithSpacesDir}/pack icon.png";
        prism.jvmArgs = [
          "-XX:+UseSerialGC"
          "-XX:+DisableExplicitGC"
        ];
      }
    ];
  };
in
runCommand "prism-test"
  {
    nativeBuildInputs = [
      jdk25
      jq
      unzip
    ];
  }
  ''
    set -euo pipefail

    # Build a minimal fake launcher library cache with spaces in its path ("launcher cache").
    # Prism normally places Minecraft's client jar into libraries/com/mojang/minecraft/<ver>/minecraft-<ver>-client.jar.
    cache="$PWD/launcher cache/libraries"
    client="$cache/com/mojang/minecraft/${minecraftVersion}/minecraft-${minecraftVersion}-client.jar"
    mkdir -p "$(dirname "$client")" instance/minecraft
    ln -s ${(mojang.getVersion minecraftVersion).clientJar} "$client"

    cd instance
    unzip -q ${pack.zip}/*.zip

    # What this checks: A pack icon stored at a path containing spaces is copied correctly to `pack.png` in the Prism .zip.
    # Why it is important: Unquoted icon paths in shell commands split on spaces and fail or copy the wrong file.
    # What it prevents: Broken Prism exports for users with icons named like `My Icon.png`.
    cmp pack.png "${iconWithSpacesDir}/pack icon.png"

    # Extract JVM args from instance.cfg and JVM args from the NeoForge component patch.
    grep '^JvmArgs=' instance.cfg | cut -d= -f2- > args
    patch=patches/net.neoforged.json
    fml=$(jq -er '.libraries[] | select(.name | startswith("net.neoforged.fancymodloader:loader:")) | .downloads.artifact.path' "$patch")
    mapfile -t jvm < <(jq -r --arg cache "$cache" '.["+jvmArgs"][] | split("''${library_directory}") | join($cache)' "$patch")
    installer="$PWD/libraries/net/neoforged/neoforge/${version}/neoforge-${version}-installer.jar"

    cd minecraft

    # Run NeoForge's own installer (`PostProcessors`) and FML's `LibraryFinder` directly against our exported instance.
    # We do this headlessly without launching a full graphical Minecraft window or requiring a Microsoft account.
    cat > Check.java <<'JAVA'
    import java.io.File;
    import java.util.jar.JarFile;
    import net.minecraftforge.installer.actions.PostProcessors;
    import net.minecraftforge.installer.actions.ProgressCallback;
    import net.minecraftforge.installer.json.Util;
    import net.neoforged.fml.loading.LibraryFinder;

    class Check {
        public static void main(String[] args) throws Exception {
            var libs = new File(System.getProperty("forgewrapper.librariesDir")).getAbsoluteFile();
            var client = new File(System.getProperty("forgewrapper.minecraft"));
            System.setProperty("libraryDirectory", libs.toString());

            var installer = LibraryFinder.findPathForMaven("net.neoforged", "neoforge", "", "installer", "${version}");
            var processors = new PostProcessors(Util.loadInstallProfile(), true, ProgressCallback.TO_STD_OUT);
            if (!processors.process(libs, client, libs.getParentFile(), installer.toFile())) {
                throw new AssertionError("NeoForge PostProcessors.process returned false");
            }

            // Verify the patched Minecraft jar contains Minecraft's main class and universal contains NeoForgeMod.
            check("minecraft-client-patched", "", "net/minecraft/client/Minecraft.class");
            check("neoforge", "universal", "net/neoforged/neoforge/common/NeoForgeMod.class");
        }

        static void check(String artifact, String classifier, String entry) throws Exception {
            var path = LibraryFinder.findPathForMaven("net.neoforged", artifact, "", classifier, "${version}");
            try (var jar = new JarFile(path.toFile())) {
                if (jar.getEntry(entry) == null) {
                    throw new AssertionError("Missing " + entry + " in " + path);
                }
            }
        }
    }
    JAVA

    # What this checks: NeoForge's installer and FML LibraryFinder find the jars we placed in our Prism instance's Maven tree
    # and successfully produce a working patched client jar without touching the internet.
    # Why it is important: Prism's NeoForge launch flow runs this exact install/profile + FML library discovery before starting the game.
    # What it prevents: Shipping a Prism .zip whose libraries layout looks right to jq but fails real NeoForge installation or FML startup.
    java @../args -Xmx768m -XX:ActiveProcessorCount=2 -Djava.awt.headless=true "''${jvm[@]}" \
      -cp "$installer:${loader.offlineRepo}/$fml" Check.java

    touch "$out"
  ''
