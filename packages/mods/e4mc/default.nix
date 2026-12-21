{
  callPackage,
  fetchFromGitHub,
  lib,
}:

let
  src = fetchFromGitHub {
    owner = "vgskye";
    repo = "e4mc-minecraft-architectury";
    rev = "1b58178c14296a48342e09161f9ef690411e6562"; # 6.2.3: rererewrite head
    hash = "sha256-1TQDSmjv622h0ehS4Y5McxpDBBwgL03LUC61hstJiEo=";
  };
in
{
  common = {
    license = lib.licenses.mit;
    purpose = [
      "client"
      "server"
    ];
  };

  versions."26.3" = {
    common = {
      version = "6.2.3";
      inherit src;
      buildMinecraftVersion = "1.20.2";
    };

    loaders = {
      fabric = {
        gradleInstallFlags = [ ":fabric:modernRemapJar" ];
        patches = [ ./patches/fabric.patch ];
        postConfigureExtra = ''
          mappings="$GRADLE_USER_HOME/caches/fabric-loom/1.20.2"
          target="$mappings/layered/working_dir/layered_hash_40359/mojang"
          mkdir -p "$target"
          cp "$mappings/client.txt" "$mappings/server.txt" "$target/"
          chmod -R u+w "$target"
        '';
        postInstall = ''
          mkdir -p $out/share/java
          find fabric/build/libs -maxdepth 1 -name '*-modern.jar' -not -name '*-dev-shadow-modern.jar' -exec cp {} $out/share/java/ \;
        '';
      };

      neoforge = {
        withLoomCache = true;
        gradleInstallFlags = [ ":neoforge:remapJar" ];
        overrides = callPackage ./architectury-loom-offline.nix { };
        patches = [ ./patches/neoforge.patch ];
        postConfigureExtra = ''
          mappings="$GRADLE_USER_HOME/caches/fabric-loom/1.20.2"
          for dir in layered_hash_40359 tmp-mojmap tmp-mojang tmp-neoforge-libs; do
            target="$mappings/layered/working_dir/$dir/mojang"
            mkdir -p "$target"
            cp "$mappings/client.txt" "$mappings/server.txt" "$target/"
            chmod -R u+w "$target"
          done
          echo "systemProp.loom.offline.manifest.dir=$mappings" >> "$GRADLE_USER_HOME/gradle.properties"
          # Architectury Loom opens NeoForge and included jars read-write in the Maven repo.
          for f in "$GRADLE_USER_HOME"/init.d/*-init.gradle; do
            repo=$(grep -o '/nix/store/[^'"'"'" ]*gradle-maven-repo' "$f" | head -n 1 || true)
            if [ -n "$repo" ]; then
              mkdir -p "$GRADLE_USER_HOME/maven-repo"
              cp -rL "$repo/." "$GRADLE_USER_HOME/maven-repo/"
              chmod -R u+w "$GRADLE_USER_HOME/maven-repo"
              sed -i "s|$repo|$GRADLE_USER_HOME/maven-repo|g" "$f"
            fi
          done
        '';
        postInstall = ''
          mkdir -p $out/share/java
          find neoforge/build/libs -maxdepth 1 -name '*.jar' -not -name '*-sources.jar' -not -name '*-javadoc.jar' -not -name '*-raw.jar' -not -name '*-dev-shadow.jar' -exec cp {} $out/share/java/ \;
        '';
      };
    };
  };
}
