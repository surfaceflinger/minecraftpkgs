{
  fetchFromGitHub,
  lib,
  gradleJdk25,
}:

let
  src = fetchFromGitHub {
    owner = "samedifferent";
    repo = "Ecologics";
    rev = "92dd17b3cf5afc6e1fa4830a41ffbc22725baa77"; # 2.7.4: 26.3-crossplatform head
    hash = "sha256-YjkjsZ/KCDVToI54rKvkSGPihpiN6EgAXuCqM4k8N+Y=";
  };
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
      inherit src;
    };

    loaders = {
      fabric = {
        buildJdk = gradleJdk25;
        gradleFlags = [
          "-Porg.gradle.java.installations.paths=${gradleJdk25}"
          "-Porg.gradle.java.installations.auto-detect=false"
        ];
        gradleInstallFlags = [ ":fabric:jar" ];
        postPatch = ''
          sed -i '/include("neoforge")/d' settings.gradle
          sed -i '/tasks.register(.mergeJars./,$d' build.gradle
        '';
        postConfigureExtra = ''
          vg="$GRADLE_USER_HOME/caches/VanillaGradle/v2"
          install -Dm644 "$loomDependencies/26.3/mojang_minecraft_info.json" "$vg/manifests/versions/26.3.json"
          sha=$(sha1sum "$vg/manifests/versions/26.3.json" | cut -d' ' -f1)
          printf '{"latest":{"release":"26.3","snapshot":"26.3"},"versions":[{"id":"26.3","type":"release","url":"https://piston-meta.mojang.com/v1/packages/%s/26.3.json","time":"2026-09-15T11:23:02+00:00","releaseTime":"2026-09-15T11:23:02+00:00","sha1":"%s","complianceLevel":1}]}\n' "$sha" "$sha" > "$vg/manifests/manifest.json"
          install -Dm644 "$loomDependencies/26.3/minecraft-client.jar" "$vg/jars/net/minecraft/client_b-bundled/26.3/client_b-bundled-26.3.jar"
          install -Dm644 "$loomDependencies/26.3/minecraft-server.jar" "$vg/jars/net/minecraft/server_b-bundled/26.3/server_b-bundled-26.3.jar"
        '';
        postInstall = ''
          mkdir -p $out/share/java
          find fabric/build/libs -maxdepth 1 -name '*.jar' -not -name '*-sources.jar' -not -name '*-javadoc.jar' -not -name '*-raw.jar' -exec cp {} $out/share/java/ \;
        '';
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
        postConfigureExtra = ''
          vg="$GRADLE_USER_HOME/caches/VanillaGradle/v2"
          install -Dm644 "$neoformArtifacts/minecraft_26.3_version_manifest.json" "$vg/manifests/versions/26.3.json"
          sha=$(sha1sum "$vg/manifests/versions/26.3.json" | cut -d' ' -f1)
          printf '{"latest":{"release":"26.3","snapshot":"26.3"},"versions":[{"id":"26.3","type":"release","url":"https://piston-meta.mojang.com/v1/packages/%s/26.3.json","time":"2026-09-15T11:23:02+00:00","releaseTime":"2026-09-15T11:23:02+00:00","sha1":"%s","complianceLevel":1}]}\n' "$sha" "$sha" > "$vg/manifests/manifest.json"
          install -Dm644 "$neoformArtifacts/minecraft_26.3_client.jar" "$vg/jars/net/minecraft/client_b-bundled/26.3/client_b-bundled-26.3.jar"
          install -Dm644 "$neoformArtifacts/minecraft_26.3_server.jar" "$vg/jars/net/minecraft/server_b-bundled/26.3/server_b-bundled-26.3.jar"
        '';
        postInstall = ''
          mkdir -p $out/share/java
          find neoforge/build/libs -maxdepth 1 -name '*.jar' -not -name '*-sources.jar' -not -name '*-javadoc.jar' -not -name '*-raw.jar' -exec cp {} $out/share/java/ \;
        '';
      };
    };
  };
}
