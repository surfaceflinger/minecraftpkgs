{
  fetchFromGitHub,
  fetchurl,
  lib,
}:

{
  common = {
    license = lib.licenses.mit;
    purpose = [
      "client"
      "server"
    ];
  };

  versions."26.3" = {
    common.version = "6.2.3";

    loaders = {
      fabric = {
        src = fetchFromGitHub {
          owner = "vgskye";
          repo = "e4mc-minecraft-architectury";
          rev = "1b58178c14296a48342e09161f9ef690411e6562"; # 6.2.3: rererewrite head
          hash = "sha256-1TQDSmjv622h0ehS4Y5McxpDBBwgL03LUC61hstJiEo=";
        };
        buildMinecraftVersion = "1.20.2";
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

      neoforge.prebuilt = {
        src = fetchurl {
          url = "https://cdn.modrinth.com/data/qANg5Jrr/versions/HXD8kS5O/e4mc-neoforge-6.2.3.jar";
          hash = "sha256-YABpLyFvqmf4pr4m+tbf/VTxwinuKQ81XNQnksTNvVc=";
        };
        name = "e4mc-neoforge-6.2.3.jar";
      };
    };
  };
}
