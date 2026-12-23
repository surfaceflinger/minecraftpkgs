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
  icon = linkFarm "prism-icon" {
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
        icon = "${icon}/pack icon.png";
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
    cache="$PWD/launcher cache/libraries"
    client="$cache/com/mojang/minecraft/${minecraftVersion}/minecraft-${minecraftVersion}-client.jar"
    mkdir -p "$(dirname "$client")" instance/minecraft
    ln -s ${(mojang.getVersion minecraftVersion).clientJar} "$client"
    cd instance
    unzip -q ${pack.zip}/*.zip
    cmp pack.png "${icon}/pack icon.png"
    grep '^JvmArgs=' instance.cfg | cut -d= -f2- > args
    patch=patches/net.neoforged.json
    fml=$(jq -er '.libraries[] | select(.name | startswith("net.neoforged.fancymodloader:loader:")) | .downloads.artifact.path' "$patch")
    mapfile -t jvm < <(jq -r --arg cache "$cache" '.["+jvmArgs"][] | split("''${library_directory}") | join($cache)' "$patch")
    installer="$PWD/libraries/net/neoforged/neoforge/${version}/neoforge-${version}-installer.jar"
    cd minecraft
    # Exercise the installer and FML directly without a launcher account or graphics context.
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
            if (!processors.process(libs, client, libs.getParentFile(), installer.toFile())) throw new AssertionError();
            check("minecraft-client-patched", "", "net/minecraft/client/Minecraft.class");
            check("neoforge", "universal", "net/neoforged/neoforge/common/NeoForgeMod.class");
        }

        static void check(String artifact, String classifier, String entry) throws Exception {
            var path = LibraryFinder.findPathForMaven("net.neoforged", artifact, "", classifier, "${version}");
            try (var jar = new JarFile(path.toFile())) {
                if (jar.getEntry(entry) == null) throw new AssertionError(path);
            }
        }
    }
    JAVA
    java @../args -Xmx768m -XX:ActiveProcessorCount=2 -Djava.awt.headless=true "''${jvm[@]}" \
      -cp "$installer:${loader.offlineRepo}/$fml" Check.java
    touch "$out"
  ''
