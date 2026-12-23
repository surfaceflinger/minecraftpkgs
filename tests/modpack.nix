{
  pkgs,
  mkModpack,
  modpackModules,
  check-mod-versions,
}:

let
  inherit (pkgs) lib runCommand;
  pack = mkModpack {
    modules = [
      ({ mods, ... }: {
        name = "Test Pack";
        version = "1";
        minecraftVersion = "26.3";
        loader = "fabric";
        configManager.enable = false;
        mods = { inherit (mods) fabric-api; };
        clientMods = { inherit (mods) debugify; };
        files = {
          "config/with spaces/client file.txt" = {
            mod = "debugify";
            text = "client";
          };
          "config/shared.txt" = {
            side = "both";
            mod = "fabric-api";
            text = "shared";
          };
          "config/server defaults.txt" = {
            side = "server";
            text = "server";
          };
          "motd.txt" = {
            side = "server";
            text = "default";
          };
        };
      })
    ];
  };
  extended = pack.extendModules { modules = [ { serverMods.fabric-api = null; } ]; };
  minimal = mkModpack {
    modules = [
      {
        name = "Minimal";
        version = "1";
        minecraftVersion = "26.3";
        loader = "fabric";
        configManager.enable = false;
      }
    ];
  };
  graphics = mkModpack {
    modules = [
      modpackModules.nat
      {
        clientMods.continuity = null;
        files."options.txt".settings.renderDistance = lib.mkForce 12;
      }
    ];
  };
  chat = minimal.extendModules {
    modules = [
      modpackModules.no-chat-reports
      { loader = lib.mkForce "neoforge"; }
    ];
  };
  delight = [
    modpackModules.matcha-flavoured
    modpackModules.delight
  ];
  clientOnly = { datapacks, ... }: {
    serverMods.cultural-delights = null;
    clientMods = throw "A server must not evaluate client-only packages";
    datapacks = { inherit (datapacks) cultural-matcha; };
  };
  first = minimal.extendModules { modules = [ clientOnly ] ++ delight; };
  last = minimal.extendModules { modules = delight ++ [ clientOnly ]; };
  withoutCompat = first.extendModules {
    modules = [ { datapacks.cultural-matcha = lib.mkForce null; } ];
  };
  conditional = minimal.extendModules {
    modules = delight ++ [
      {
        datapackRequirements.matcha-flavoured = "naturalist";
        serverMods.naturalist = null;
      }
    ];
  };
  noMatcha = conditional.extendModules {
    modules = [ { datapacks.matcha-flavoured = lib.mkForce null; } ];
  };
  needsGlobal = minimal.extendModules {
    modules = [
      ({ datapacks, ... }: {
        datapacks = { inherit (datapacks) continents; };
        datapackRequirements.continents = "global-datapacks";
      })
    ];
  };
  optOut = needsGlobal.extendModules { modules = [ { serverMods.global-datapacks = null; } ]; };
  mismatch = minimal.extendModules { modules = [ { loaderVersion = "0.0.1"; } ]; };
  externalLoader = minimal.extendModules {
    modules = [
      ({ datapacks, ... }: {
        loaderPackage = null;
        loaderVersion = minimal.config.loaderVersion;
        datapacks = { inherit (datapacks) matcha-flavoured; };
        mods.global-datapacks = null;
        mods.consumer = runCommand "consumer.jar" { meta.license = lib.licenses.mit; } ''
          echo '{"schemaVersion":1,"id":"consumer","version":"1","depends":{"mixinextras":"*"}}' > fabric.mod.json
          ${pkgs.zip}/bin/zip -q "$out" fabric.mod.json
        '';
      })
    ];
  };
  resources = minimal.extendModules {
    modules = [
      ({ resourcepacks, ... }: {
        resourcepacks = {
          inherit (resourcepacks) mod-menu-helper;
          single = runCommand "single.zip" { } ''
            cp ${resourcepacks.sodium-translations}/share/minecraft/resourcepacks/*.zip "$out"
          '';
        };
      })
    ];
  };
  wrongTarget = minimal.extendModules {
    modules = [
      {
        loader = lib.mkForce "neoforge";
        minecraftVersion = lib.mkForce "26.2";
      }
    ];
  };
  externalWrongTarget = wrongTarget.extendModules {
    modules = [
      {
        loaderPackage = null;
        loaderVersion = wrongTarget.config.loaderVersion;
      }
    ];
  };
  customFiles = resources.extendModules {
    modules = [
      ({ resourcepacks, ... }: {
        resourcepacks.other = pkgs.symlinkJoin {
          name = "resources";
          paths = [
            resourcepacks.chat-reporting-helper
            resourcepacks.sodium-translations
          ];
        };
        files."options.txt".settings.renderDistance = 18;
        prism.maxMemory = 6144;
        icon = ./modpack.nix;
        shaderpacks.aurora = runCommand "Aurora.zip" { } ''
          cp ${resourcepacks.sodium-translations}/share/minecraft/resourcepacks/*.zip "$out"
        '';
        activeShaderpack = "Aurora.zip";
      })
    ];
  };
  managed = minimal.extendModules {
    modules = [
      {
        configManager.enable = lib.mkForce true;
        files."config/fabric_loader_dependencies.json".settings.overrides = { };
        files."config/default.json".settings.enabled = true;
      }
    ];
  };
  explicit = resources.extendModules {
    modules = [
      {
        files."options.txt".text = "renderDistance:16";
        activeShaderpack = "Aurora.zip";
        files."config/iris.properties".source = pkgs.writeText "external" "shaderPack=manual";
      }
    ];
  };
  collision = pack.extendModules {
    modules = [
      {
        files."mods/extra.jar" = {
          side = "both";
          text = "unverified";
        };
      }
    ];
  };
  custom = pkgs.writeTextFile {
    name = "custom-server-config";
    destination = "/config/shared.txt";
    text = "local";
  };
  fakeServer = pkgs.writeShellScript "fake-server" ''
    echo 'Missing metadata in pack file/broken.zip'
    printf 'Starting\nDone (0.1s)! For help, type "help"\n'
    read -r command
    if [ "$command" = 'datapack list enabled' ]; then
      echo 'There are 2 data pack(s) enabled: [vanilla (built-in)], [file/valid.zip (world)]'
      read -r command
    fi
    test "$command" = stop || exit 1
    case "$1" in
      crash) echo 'Encountered an unexpected exception' ;;
      shutdown) echo 'Exception stopping the server' ;;
      close) echo 'Exception closing the level' ;;
      unlock) echo 'Failed to unlock level' ;;
    esac
  '';
  stalled = pkgs.writeShellScript "stalled-server" ''
    printf 'Starting'
    read -r command
  '';
in
{
  modpack-verifier =
    runCommand "modpack-verifier"
      {
        nativeBuildInputs = [
          pkgs.python3
          pkgs.patch
          check-mod-versions
        ];
      }
      ''
        ln -s ${../lib} lib
        ln -s ${../scripts} scripts
        python3 ${./test_modpack.py}
        python3 ${./test_maintenance.py}
        python3 lib/smoke-test.py --runner ${fakeServer} --workdir fake --log-out fake.log --timeout 5 --expect-datapack valid.zip
        for case in missing crash shutdown close unlock; do
          pack=valid.zip
          if [ "$case" = missing ]; then pack=broken.zip; fi
          status=0
          python3 lib/smoke-test.py --runner ${fakeServer} --workdir "$case" --log-out "$case.log" --timeout 5 --expect-datapack "$pack" || status=$?
          test "$status" = 1
        done
        status=0
        timeout 5 python3 lib/smoke-test.py --runner ${stalled} --workdir stalled --log-out stalled.log --timeout 1 >stalled.out 2>&1 || status=$?
        test "$status" = 1
        touch "$out"
      '';

  modpack =
    assert first.server.manifest.drvPath == withoutCompat.server.manifest.drvPath;
    assert last.server.manifest.drvPath == withoutCompat.server.manifest.drvPath;
    assert conditional.server.manifest.drvPath == noMatcha.server.manifest.drvPath;
    assert needsGlobal.server.symlinks ? datapacks;
    assert optOut.server.manifest.drvPath == minimal.server.manifest.drvPath;
    assert optOut.zip.manifest.drvPath == needsGlobal.zip.manifest.drvPath;
    assert
      builtins.attrNames chat.config.mods == [
        "no-chat-reports"
        "no-chat-restrictions"
      ];
    assert graphics.config.files."options.txt".settings.renderDistance == 12;
    assert graphics.config.files."options.txt".settings.graphicsPreset == "\"custom\"";
    assert graphics.config.extraResourcePacks == [ ];
    assert !(builtins.tryEval mismatch.server.drvPath).success;
    assert !(builtins.tryEval mismatch.zip.drvPath).success;
    assert !(builtins.tryEval wrongTarget.server.drvPath).success;
    assert !(builtins.tryEval wrongTarget.zip.drvPath).success;
    assert !(builtins.tryEval externalLoader.zip.drvPath).success;
    assert !(builtins.tryEval externalLoader.server.drvPath).success;
    assert !(builtins.tryEval externalWrongTarget.mrpack.drvPath).success;
    assert lib.all
      (
        path:
        let
          bad = minimal.extendModules { modules = [ { files.${path}.text = "unverified"; } ]; };
        in
        !(builtins.tryEval bad.zip.drvPath).success
      )
      [
        "datapacks/extra.zip"
        "resourcepacks/extra.zip"
        "shaderpacks/extra.zip"
        "config/modpack_defaults/datapacks/extra.zip"
        "config/modpack_defaults/config/modpack_defaults/mods/extra.jar"
      ];
    assert !(builtins.tryEval collision.server.drvPath).success;
    assert !(builtins.tryEval collision.mrpack.drvPath).success;
    assert
      builtins.attrNames extended.server.symlinks == [
        "config/server defaults.txt"
        "mods"
        "motd.txt"
      ];
    runCommand "modpack-test"
      {
        nativeBuildInputs = [
          pkgs.unzip
          pkgs.jq
          pkgs.python3
        ];
      }
      ''
        unzip -q ${extended.mrpack}/*.mrpack
        test "$(cat 'overrides/config/with spaces/client file.txt')" = client
        test "$(cat overrides/config/shared.txt)" = shared
        jq -e '.versionId | startswith("1+")' modrinth.index.json
        defaultId=$(unzip -p ${minimal.mrpack}/*.mrpack modrinth.index.json | jq -r .versionId)
        unzip -p ${mismatch.mrpack}/*.mrpack modrinth.index.json |
          jq -e --arg old "$defaultId" '.dependencies["fabric-loader"] == "0.0.1" and .versionId != $old'
        unzip -q ${resources.zip}/*.zip
        test -f minecraft/resourcepacks/single.zip
        helper=$(basename minecraft/resourcepacks/mod-menu-helper-*.zip)
        grep '^resourcePacks:' minecraft/options.txt | cut -d: -f2- |
          jq -e --arg helper "file/$helper" 'contains([$helper,"file/single.zip"])'
        grep '^incompatibleResourcePacks:' minecraft/options.txt | cut -d: -f2- |
          jq -e --arg helper "file/$helper" '. == [$helper]'
        jq -e '.free == null and .unknownLicenses == ["resourcepacks/single.zip"]' ${resources.zip.manifest}
        jq -e '(.mods | keys) == ["consumer"] and .free == false and (.unfreeAssets == (.assets | keys))' ${externalLoader.mrpack.manifest}
        grep -Fx 'version:5023' minecraft/options.txt
        unzip -q ${customFiles.zip}/*.zip -d combined
        cmp ${./modpack.nix} combined/pack.nix
        test -f combined/minecraft/resourcepacks/single.zip
        test -f combined/minecraft/shaderpacks/Aurora.zip
        grep -Fx 'shaderPack = Aurora.zip' combined/minecraft/config/iris.properties
        unzip -p ${explicit.zip}/*.zip minecraft/config/iris.properties | grep -Fx 'shaderPack=manual'
        unzip -p ${explicit.zip}/*.zip minecraft/options.txt | grep -Fx 'renderDistance:16'
        grep '^resourcePacks:' combined/minecraft/options.txt | cut -d: -f2- |
          jq -e --argjson names "$(jq '[.assets | keys[] | select(startswith("resourcepacks/")) | sub("^resourcepacks/"; "file/")]' ${customFiles.zip.manifest})" \
            'sort == (["vanilla"] + $names | sort)'
        python3 ${../scripts/diff-pack.sh} ${resources.zip.manifest} ${customFiles.zip.manifest} > changes
        grep -F 'options.txt: sha256:' changes
        grep -F 'instance.cfg: sha256:' changes
        unzip -p ${managed.zip}/*.zip minecraft/config/fabric_loader_dependencies.json | jq -e '.version == 1'
        unzip -p ${managed.zip}/*.zip minecraft/config/modpack_defaults/config/default.json | jq -e '.enabled'
        python3 ${./test_server.py} ${lib.getExe minimal.server.run} ${../lib/smoke-test.py}

        export JAVA_OPTS=-version
        mkdir server
        echo custom > server/motd.txt
        ${lib.getExe extended.server.run} server
        test "$(readlink server/mods)" = ${extended.server.symlinks.mods}
        ${lib.getExe pack.server.run} server
        test "$(cat server/motd.txt)" = custom
        test "$(cat 'server/config/server defaults.txt')" = server
        test "$(readlink server/mods)" = ${pack.server.symlinks.mods}
        cmp server/config/shared.txt ${pack.server.symlinks."config/shared.txt"}
        ${lib.getExe minimal.server.run} server
        test "$(find server -type l -printf '%P\n')" = mods
        test "$(cat server/motd.txt)" = custom

        mkdir -p custom/config
        ln -s ${custom}/config/shared.txt custom/config/shared.txt
        ln -s ${pkgs.writeText "custom-motd" "mine"} custom/motd.txt
        ${lib.getExe pack.server.run} custom
        test "$(cat custom/motd.txt)" = mine
        test "$(cat custom/config/shared.txt)" = local

        mkdir -p existing/mods
        echo mine > existing/mods/local.jar
        if ${lib.getExe pack.server.run} existing 2>existing.err; then exit 1; fi
        test "$(ls -A existing)" = mods
        test "$(cat existing/mods/local.jar)" = mine
        touch "$out"
      '';
}
