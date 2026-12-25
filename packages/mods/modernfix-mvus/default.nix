{
  fetchFromGitHub,
  lib,
  runCommand,
}:

let
  mvusNeoforgeSrc = fetchFromGitHub {
    owner = "coredex-source";
    repo = "ModernFix---mVUS";
    rev = "46dd774f25545d8fe69d08f79dad73df18c7b708"; # 5.29.1: patch-base/neoforge-26.4
    hash = "sha256-zxyQZC1Tvhgj2lYmlV2mE0730noE1+CEycJFZhvnvPU=";
  };
  upstreamNeoforgeSrc = fetchFromGitHub {
    owner = "embeddedt";
    repo = "ModernFix";
    rev = "b534a2d6aaa03a066da52a6562cd0fb89b7d6d66"; # 5.29.1 upstream stonecutter commit
    hash = "sha256-5JCRv1u3fkKFXxuCDmPJuGGOLFRTZBeTUOnM9sE/QbY=";
  };
  neoforgeSrc = runCommand "modernfix-mvus-neoforge-src" { } ''
    cp -r ${upstreamNeoforgeSrc} "$out"
    chmod -R u+w "$out"
    for p in ${mvusNeoforgeSrc}/patches/*.patch; do
      patch -d "$out" -p1 < "$p"
    done
    # Apply Stonecutter 26.3 switched tree before gradle2nix runs.
    patch -d "$out" -p1 < ${./patches/neoforge-26_3.patch}
  '';
in
{
  common = {
    license = lib.licenses.lgpl3Plus;
    purpose = [
      "client"
      "server"
    ];
  };

  versions."26.3".loaders = {
    fabric = {
      version = "5.27.21-build.2";
      src = fetchFromGitHub {
        owner = "coredex-source";
        repo = "ModernFix---mVUS";
        rev = "4c4166a3043c65847c5aafa7d03f25c200fccd2c"; # 5.27.21-build.2: fabric/26.3 head
        hash = "sha256-v04VolQeK5C1cFrcKOx49YCdV8A44mGro7Da590F/Sk=";
      };
    };

    neoforge = {
      version = "5.29.1+mc26.3";
      licenseFiles = [ "LICENSE" ];
      src = neoforgeSrc;
      withStonecutter = true;
      gradleFlags = [ "--no-configuration-cache" ];
      gradleInstallFlags = [ ":26.3:build" ];
      # Reproducibility: sort annotation-processor generated mixin names deterministically.
      patches = [ ./patches/neoforge.patch ];
      postPatch = ''
        sed -i 's/versions("1.20.1", "1.21.1", "26.1.2", "26.2", "26.3", "26.4.1")/versions("26.3")/' settings.gradle.kts
        sed -i 's/version = gitVersion.get()/version = "5.29.1+mc26.3"/' build.gradle.kts
        sed -i "s/val release = gitVersion.get().substringBefore('+')/val release = \"5.29.1\"/" build.gradle.kts
        cat >> build.gradle.kts <<'EOF'

        tasks.named("createMinecraftArtifacts") {
            dependsOn(":26.3:stonecutterGenerate")
        }
        EOF
      '';
      jarDir = "versions/26.3/build/libs";
    };
  };
}
