{
  fetchFromGitHub,
  jq,
  lib,
  mojang,
}:

let
  mc = mojang.getVersion "26.3";
  # VanillaGradle checks the bytes of the pinned (reformatted) manifest.
  sha1 = builtins.hashFile "sha1" mc.manifestFile;
in
{
  common = {
    license = [
      lib.licenses.mit
      lib.licenses.unfree # resources
    ];
    purpose = [
      "client"
      "server"
    ];
  };

  versions."26.3" = {
    common = {
      version = "2.7.4";
      licenseFiles = [ "LICENSE" ];
      src = fetchFromGitHub {
        owner = "samedifferent";
        repo = "Ecologics";
        rev = "92dd17b3cf5afc6e1fa4830a41ffbc22725baa77"; # 2.7.4: 26.3-crossplatform head
        hash = "sha256-YjkjsZ/KCDVToI54rKvkSGPihpiN6EgAXuCqM4k8N+Y=";
      };
      postConfigureExtra = ''
        vg="$GRADLE_USER_HOME/caches/VanillaGradle/v2"
        install -Dm644 ${mc.manifestFile} "$vg/manifests/versions/26.3.json"
        ${lib.getExe jq} --arg sha1 ${sha1} '{
          latest: {release: .id, snapshot: .id},
          versions: [{id, type, releaseTime, time, complianceLevel, $sha1,
            url: "https://piston-meta.mojang.com/v1/packages/\($sha1)/\(.id).json"}]
        }' ${mc.manifestFile} > "$vg/manifests/manifest.json"
        install -Dm644 ${mc.clientJar} "$vg/jars/net/minecraft/client_b-bundled/26.3/client_b-bundled-26.3.jar"
        install -Dm644 ${mc.serverJar} "$vg/jars/net/minecraft/server_b-bundled/26.3/server_b-bundled-26.3.jar"
      '';
    };

    loaders = {
      fabric = {
        gradleInstallFlags = [ ":fabric:jar" ];
        postPatch = ''
          sed -i '/include("neoforge")/d' settings.gradle
          sed -i '/tasks.register(.mergeJars./,$d' build.gradle
        '';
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
        jarDir = "neoforge/build/libs";
      };
    };
  };
}
