{
  builderHelpers,
  callPackage,
  fetchFromGitHub,
  lib,
  replaceVars,
}:

let
  platform = loader: replaceVars ./patches/common.patch { inherit loader; };
  mappings = extra: ''
    mappings="$GRADLE_USER_HOME/caches/fabric-loom/1.20.2"
    for dir in layered_hash_40359 ${extra}; do
      install -Dm644 -t "$mappings/layered/working_dir/$dir/mojang" "$mappings/"{client,server}.txt
    done
  '';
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
      licenseFiles = [ "LICENSE" ];
      inherit src;
      buildMinecraftVersion = "1.20.2";
    };

    loaders = {
      fabric = {
        gradleInstallFlags = [ ":fabric:modernRemapJar" ];
        patches = [ (platform "fabric") ];
        postConfigureExtra = mappings "";
        postInstall = ''
          mkdir -p $out/share/java
          find fabric/build/libs -maxdepth 1 -name '*-modern.jar' -not -name '*-dev-shadow-modern.jar' -exec cp -t "$out/share/java" {} +
        '';
      };

      neoforge = {
        withLoomCache = true;
        # Reproducibility: normalize timestamps on remapped and nested jars.
        normalizeJars = true;
        gradleInstallFlags = [ ":neoforge:remapJar" ];
        overrides = callPackage ./architectury-loom-offline.nix { };
        patches = [ (platform "neoforge") ];
        postConfigureExtra =
          # Reproducibility: pin Architectury's generated project ID from src.rev.
          builderHelpers.seedArchitecturyProject src.rev
          + mappings "tmp-mojmap tmp-mojang tmp-neoforge-libs"
          + ''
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
        jarDir = "neoforge/build/libs";
        excludeJars = [ "*-dev-shadow.jar" ];
      };
    };
  };
}
