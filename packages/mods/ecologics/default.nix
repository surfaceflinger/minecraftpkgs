{ fetchFromGitHub, lib }:

let
  mkVanillaGradleCache =
    {
      manifest,
      clientJar,
      serverJar,
    }:
    ''
      vg="$GRADLE_USER_HOME/caches/VanillaGradle/v2"
      install -Dm644 "${manifest}" "$vg/manifests/versions/26.3.json"
      sha=$(sha1sum "$vg/manifests/versions/26.3.json" | cut -d' ' -f1)
      printf '{"latest":{"release":"26.3","snapshot":"26.3"},"versions":[{"id":"26.3","type":"release","url":"https://piston-meta.mojang.com/v1/packages/%s/26.3.json","time":"2026-09-15T11:23:02+00:00","releaseTime":"2026-09-15T11:23:02+00:00","sha1":"%s","complianceLevel":1}]}\n' "$sha" "$sha" > "$vg/manifests/manifest.json"
      install -Dm644 "${clientJar}" "$vg/jars/net/minecraft/client_b-bundled/26.3/client_b-bundled-26.3.jar"
      install -Dm644 "${serverJar}" "$vg/jars/net/minecraft/server_b-bundled/26.3/server_b-bundled-26.3.jar"
    '';
in
{
  common = {
    license = lib.licenses.unfree;
    purpose = [
      "client"
      "server"
    ];
  };

  versions."26.3" = {
    common = {
      version = "2.7.4";
      src = fetchFromGitHub {
        owner = "samedifferent";
        repo = "Ecologics";
        rev = "92dd17b3cf5afc6e1fa4830a41ffbc22725baa77"; # 2.7.4: 26.3-crossplatform head
        hash = "sha256-YjkjsZ/KCDVToI54rKvkSGPihpiN6EgAXuCqM4k8N+Y=";
      };
    };

    loaders = {
      fabric = {
        gradleInstallFlags = [ ":fabric:jar" ];
        postPatch = ''
          sed -i '/include("neoforge")/d' settings.gradle
          sed -i '/tasks.register(.mergeJars./,$d' build.gradle
        '';
        postConfigureExtra = mkVanillaGradleCache {
          manifest = "$loomDependencies/26.3/mojang_minecraft_info.json";
          clientJar = "$loomDependencies/26.3/minecraft-client.jar";
          serverJar = "$loomDependencies/26.3/minecraft-server.jar";
        };
        jarDir = "fabric/build/libs";
      };

      neoforge = {
        gradleInstallFlags = [ ":neoforge:jar" ];
        postPatch = ''
          sed -i '/include("fabric")/d' settings.gradle
          sed -i '/tasks.register(.mergeJars./,$d' build.gradle
          cat >> neoforge/build.gradle <<'EOF'

          configurations.configureEach {
              exclude group: 'org.osgi'
              exclude group: 'biz.aQute.bnd'
          }
          EOF
        '';
        postConfigureExtra = mkVanillaGradleCache {
          manifest = "$neoformArtifacts/minecraft_26.3_version_manifest.json";
          clientJar = "$neoformArtifacts/minecraft_26.3_client.jar";
          serverJar = "$neoformArtifacts/minecraft_26.3_server.jar";
        };
        jarDir = "neoforge/build/libs";
      };
    };
  };
}
