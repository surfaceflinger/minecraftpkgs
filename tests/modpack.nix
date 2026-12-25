{
  pkgs,
  mods,
  mkModpack,
  modpackModules,
  check-mod-versions,
}:

let
  inherit (pkgs) lib runCommand;

  # --- Small reading helpers so assertions read like plain English ---
  # Nix builds lazily; `canBuild` returns true if a target's build recipe evaluates without throwing an error.
  canBuild = target: (builtins.tryEval target.drvPath).success;
  cannotBuild = target: !(canBuild target);

  # Two targets produce the exact same build plan (same derivation hash).
  producesSameBuild = a: b: a.drvPath == b.drvPath;

  # Names of mods enabled for a pack configuration.
  enabledModNames = packConfig: builtins.attrNames packConfig.mods;

  # A tiny hand-crafted mod jar used to test verifier failures with no outside downloads.
  consumerMod = runCommand "consumer.jar" { meta.license = lib.licenses.mit; } ''
    echo '{"schemaVersion":1,"id":"consumer","version":"1","depends":{"mixinextras":"*"}}' > fabric.mod.json
    ${pkgs.zip}/bin/zip -q "$out" fabric.mod.json
  '';

  # --- Shared base pack: Fabric client+server pack with Config Manager disabled ---
  basePack = mkModpack {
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

  # Removes fabric-api on the server only -> debugify and fabric-api client configs drop on the matching sides.
  serverWithoutFabric = basePack.extendModules { modules = [ { serverMods.fabric-api = null; } ]; };

  emptyPack = mkModpack {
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

  # Extends nat via modpackModules by name and overrides a setting + removes Continuity client-side.
  natWithOverrides = mkModpack {
    modules = [
      modpackModules.nat
      {
        clientMods.continuity = null;
        files."options.txt".settings.renderDistance = lib.mkForce 12;
      }
    ];
  };

  # Applies the no-chat-reports feature mixin on NeoForge (feature must pick the right mod for that loader).
  noChatOnNeoForge = emptyPack.extendModules {
    modules = [
      modpackModules.no-chat-reports
      { loader = lib.mkForce "neoforge"; }
    ];
  };

  matchaAndDelight = [
    modpackModules.matcha-flavoured
    modpackModules.delight
  ];

  # Used twice with reversed import order to prove `delight` requirements are import-order-independent.
  # Also throws if `clientMods` is ever evaluated on the server, catching server/client leakage.
  serverRemovesCulturalDelights = { datapacks, ... }: {
    serverMods.cultural-delights = null;
    clientMods = throw "A server must not evaluate client-only packages";
    datapacks = { inherit (datapacks) cultural-matcha; };
  };

  delightBeforeRemoval = emptyPack.extendModules {
    modules = [ serverRemovesCulturalDelights ] ++ matchaAndDelight;
  };
  delightAfterRemoval = emptyPack.extendModules {
    modules = matchaAndDelight ++ [ serverRemovesCulturalDelights ];
  };
  serverWithoutCulturalMatcha = delightBeforeRemoval.extendModules {
    modules = [ { datapacks.cultural-matcha = lib.mkForce null; } ];
  };

  # Datapack that requires naturalist, but naturalist is removed from the server -> datapack skipped on server.
  datapackNeedsNaturalist = emptyPack.extendModules {
    modules = matchaAndDelight ++ [
      {
        datapackRequirements.matcha-flavoured = "naturalist";
        serverMods.naturalist = null;
      }
    ];
  };
  # Same, with matcha-flavoured base datapack also force-removed -> identical server output.
  datapackNeedsNaturalistAndNoBaseMatcha = datapackNeedsNaturalist.extendModules {
    modules = [ { datapacks.matcha-flavoured = lib.mkForce null; } ];
  };

  # Datapack requiring global-datapacks; since global-datapacks is auto-injected for datapacks, this should qualify.
  datapackNeedsGlobalDatapacks = emptyPack.extendModules {
    modules = [
      ({ datapacks, ... }: {
        datapacks = { inherit (datapacks) continents; };
        datapackRequirements.continents = "global-datapacks";
      })
    ];
  };
  # Explicit opt-out of global-datapacks removes both the mod and (on server) the dependent datapack.
  optedOutOfGlobalDatapacks = datapackNeedsGlobalDatapacks.extendModules {
    modules = [ { serverMods.global-datapacks = null; } ];
  };

  wrongLoaderVersion = emptyPack.extendModules { modules = [ { loaderVersion = "0.0.1"; } ]; };

  # mrpack where launcher fetches loader itself (loaderPackage = null) and global-datapacks is removed while
  # datapack matcha-flavoured still needs global-datapacks to load on a server -> must fail verification.
  externalLoaderMissingGlobalDatapacks = emptyPack.extendModules {
    modules = [
      ({ datapacks, ... }: {
        loaderPackage = null;
        loaderVersion = emptyPack.config.loaderVersion;
        datapacks = { inherit (datapacks) matcha-flavoured; };
        mods.global-datapacks = null;
        mods.consumer = consumerMod;
      })
    ];
  };

  wrongNeoForgeForMc = emptyPack.extendModules {
    modules = [
      {
        loader = lib.mkForce "neoforge";
        minecraftVersion = lib.mkForce "26.2";
      }
    ];
  };
  externalWrongNeoForgeForMc = wrongNeoForgeForMc.extendModules {
    modules = [
      {
        loaderPackage = null;
        loaderVersion = wrongNeoForgeForMc.config.loaderVersion;
      }
    ];
  };

  packWithSingleResourcePackAndHelper = emptyPack.extendModules {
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

  packWithExtraResourcesShaderAndIcon = packWithSingleResourcePackAndHelper.extendModules {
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

  packWithConfigManagerAndFabricLoaderJson = emptyPack.extendModules {
    modules = [
      {
        configManager.enable = lib.mkForce true;
        files."config/fabric_loader_dependencies.json".settings.overrides = { };
        files."config/default.json".settings.enabled = true;
      }
    ];
  };

  packWithManualOptionsAndIrisOverrides = packWithSingleResourcePackAndHelper.extendModules {
    modules = [
      {
        files."options.txt".text = "renderDistance:16";
        activeShaderpack = "Aurora.zip";
        files."config/iris.properties".source = pkgs.writeText "external" "shaderPack=manual";
      }
    ];
  };

  packWritingIntoModsFolder = basePack.extendModules {
    modules = [
      {
        files."mods/extra.jar" = {
          side = "both";
          text = "unverified";
        };
      }
    ];
  };

  packWithAllConfigFormats = emptyPack.extendModules {
    modules = [
      {
        files = {
          "config/sample.toml".settings = {
            enabled = true;
            limit = 4;
          };
          "config/sample.properties".settings = {
            enableFeature = true;
            maxCount = 8;
          };
          "config/custom.cfg" = {
            format = "colon";
            settings = {
              flag = true;
              items = [
                "a"
                "b"
              ];
            };
          };
        };
      }
    ];
  };

  lithiumFabric = mods.legacyPackages."26.3".fabric.lithium;
  lithiumNeoForge = mods.legacyPackages."26.3".neoforge.lithium;
  zoomifyFabric = mods.legacyPackages."26.3".fabric.zoomify;
  zoomifyNeoForge = mods.legacyPackages."26.3".neoforge.zoomify;
  controlifyFabric = mods.legacyPackages."26.3".fabric.controlify;
  controlifyNeoForge = mods.legacyPackages."26.3".neoforge.controlify;
  naturalistFabric = mods.legacyPackages."26.3".fabric.naturalist;

  # Synthetic stub evaluation of lib/mkMod.nix to verify globalCommon // mcCommon // loaderCfg precedence.
  stubLoader =
    args:
    let
      stub = args // {
        src = "stub-src";
        postPatch = "";
        buildJdk = "stub-jdk";
        gradle.version = "9.0";
        gradleInstallFlags = [ "assemble" ];
        overrideAttrs = f: stub // (f stub);
      };
    in
    stub;
  mkModPrecedence = import ../lib/mkMod.nix {
    inherit lib;
    inherit (pkgs) callPackage writeText;
    gradle2nix = pkgs.coreutils;
    gradleJdk25 = "stub-jdk25";
    loaders = {
      fabric = stubLoader;
      neoforge = stubLoader;
    };
    prebuiltBuilder = stubLoader;
  } ./fixtures/mkmod;
  precedenceFabric = mkModPrecedence.legacyPackages."26.3".fabric.sample;
  precedenceNeoForge = mkModPrecedence.legacyPackages."26.3".neoforge.sample;

  # Local file used to simulate a player's own symlinked config surviving a pack upgrade.
  userOwnedConfigFile = pkgs.writeTextFile {
    name = "custom-server-config";
    destination = "/config/shared.txt";
    text = "local";
  };

  # Fake server binary that pretends to boot, answers datapack list queries, and can simulate
  # specific failure modes (crash, shutdown error, level close error, level unlock error, missing pack).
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

  # Fake server that prints "Starting" without a newline and never prints Done (hangs on startup).
  stalledServer = pkgs.writeShellScript "stalled-server" ''
    printf 'Starting'
    read -r command
  '';

in
{
  # Runs fast Python unit tests plus smoke-test failure-mode tests against fake servers.
  modpack-verifier =
    runCommand "modpack-verifier"
      {
        nativeBuildInputs = [
          pkgs.jdk25
          pkgs.python3
          pkgs.patch
          check-mod-versions
        ];
      }
      ''
        set -euo pipefail
        ln -s ${../lib} lib
        ln -s ${../scripts} scripts
        python3 ${./test_modpack.py}
        python3 ${./test_maintenance.py}

        # What this checks: A server printing `Missing metadata in pack file/valid.zip` (a benign missing metadata line
        # for a non-mod zip) and reaching Done with valid.zip enabled is accepted by smoke-test.py.
        # Why it is important: Minecraft logs "Missing metadata" for vanilla/format-less zips even when they load fine.
        # What it prevents: False smoke-test failures on valid datapacks that log benign warnings.
        python3 lib/modpack/helpers/smoke-test.py --runner ${fakeServer} --workdir fake --log-out fake.log --timeout 5 --expect-datapack valid.zip

        # What this checks: smoke-test.py returns exit code 1 for every fatal scenario even when the process itself exits 0
        # (missing datapack, exception on tick, shutdown exception, world-close exception, level-unlock failure, startup hang).
        # Why it is important: Minecraft sometimes exits with code 0 despite logging fatal errors or failing to load datapacks.
        # What it prevents: Broken server packs "passing" smoke tests just because the JVM exited 0.
        for scenario in missing_datapack crash shutdown close unlock; do
          case "$scenario" in
            missing_datapack) expected_pack="broken.zip"; workdir="missing" ;;
            *)                expected_pack="valid.zip";  workdir="$scenario" ;;
          esac
          status=0
          python3 lib/modpack/helpers/smoke-test.py --runner ${fakeServer} --workdir "$workdir" --log-out "$workdir.log" --timeout 5 --expect-datapack "$expected_pack" || status=$?
          if [ "$status" -ne 1 ]; then
            echo "smoke-test expected exit 1 for scenario '$scenario', got $status" >&2
            exit 1
          fi
        done

        status=0
        timeout 5 python3 lib/modpack/helpers/smoke-test.py --runner ${stalledServer} --workdir stalled --log-out stalled.log --timeout 1 >stalled.out 2>&1 || status=$?
        if [ "$status" -ne 1 ]; then
          echo "smoke-test expected timeout exit 1 for stalled server, got $status" >&2
          exit 1
        fi
        touch "$out"
      '';

  modpack =
    # --- 1. Module evaluation & composition assertions (run before building anything) ---

    # What this checks: Removing `cultural-delights` from `serverMods` removes `cultural-matcha` even when the removal comes BEFORE `delight` in imports.
    # Why it is important: `delight` adds compatibility datapacks depending on other modules' mod selections.
    # What it prevents: Import order causing server packs to keep datapacks for mods disabled on the server.
    assert producesSameBuild delightBeforeRemoval.server.manifest
      serverWithoutCulturalMatcha.server.manifest;

    # What this checks: The same removal works when placed AFTER `delight` in imports.
    # Why it is important: NixOS modules are order-independent by contract; feature mixins must respect that.
    # What it prevents: Subtle order-dependent bugs when users compose packs in different import sequences.
    assert producesSameBuild delightAfterRemoval.server.manifest
      serverWithoutCulturalMatcha.server.manifest;

    # What this checks: Removing naturalist on the server removes the compat datapack that lists naturalist as a `datapackRequirements` mod.
    # Why it is important: Compatibility datapacks reference items/recipes from their companion mods.
    # What it prevents: Broken or error-spamming compat datapacks loading on servers without their companion mod.
    assert producesSameBuild datapackNeedsNaturalist.server.manifest
      datapackNeedsNaturalistAndNoBaseMatcha.server.manifest;

    # What this checks: A datapack requiring `global-datapacks` still gets its `datapacks` folder on the server (global-datapacks was auto-injected).
    # Why it is important: global-datapacks is added automatically when datapacks exist; requirements must see that injection.
    # What it prevents: `datapackRequirements` rejecting auto-injected global-datapacks or circular evaluation.
    assert builtins.hasAttr "datapacks" datapackNeedsGlobalDatapacks.server.symlinks;

    # What this checks: Explicitly setting `serverMods.global-datapacks = null` removes global-datapacks and leaves the server identical to an empty pack.
    # Why it is important: Automatic injection must always yield to an explicit user opt-out.
    # What it prevents: Automatic datapack features overriding user intent on servers.
    assert producesSameBuild optedOutOfGlobalDatapacks.server.manifest emptyPack.server.manifest;

    # What this checks: Setting `serverMods.global-datapacks = null` leaves the client `.zip` identical to the pack WITH global-datapacks.
    # Why it is important: Opting out on the server side must not affect client side selection.
    # What it prevents: Server-side settings accidentally leaking into and stripping client packs.
    assert producesSameBuild optedOutOfGlobalDatapacks.zip.manifest
      datapackNeedsGlobalDatapacks.zip.manifest;

    # What this checks: Applying `no-chat-reports` feature mixin to a NeoForge pack selects `no-chat-reports` + `no-chat-restrictions` packages.
    # Why it is important: Feature mixins are multi-loader and must translate to the right package set for NeoForge.
    # What it prevents: Feature mixins silently failing to add mods on non-default loaders.
    assert
      enabledModNames noChatOnNeoForge.config == [
        "no-chat-reports"
        "no-chat-restrictions"
      ];

    # What this checks: `wrongLoaderVersion` ("0.0.1" vs bundled loader "0.20.1") fails for both `.server` and `.zip`.
    # Why it is important: Both `.server` and `.zip` bundle a loader jar that must match the requested loaderVersion.
    # What it prevents: Server and Prism bundles launching with a different loader version than metadata claims.
    assert lib.all cannotBuild [
      wrongLoaderVersion.server
      wrongLoaderVersion.zip
    ];

    # What this checks: Targeting Minecraft 26.2 with NeoForge built for 26.3 fails both `.server` and `.zip`.
    # Why it is important: NeoForge versions are tied to exact Minecraft versions; bundling a mismatched loader cannot run.
    # What it prevents: Broken server and Prism exports with incompatible loader/Minecraft pairs.
    assert lib.all cannotBuild [
      wrongNeoForgeForMc.server
      wrongNeoForgeForMc.zip
    ];

    # What this checks: Neither `.zip` nor `.server` can use `loaderPackage = null` (they bundle loader files offline).
    # Why it is important: Only launcher-managed `.mrpack` clients can fetch their loader outside Nix.
    # What it prevents: `.zip` or `.server` outputs missing their loader jars.
    assert lib.all cannotBuild [
      externalLoaderMissingGlobalDatapacks.zip
      externalLoaderMissingGlobalDatapacks.server
    ];

    # What this checks: Even an `.mrpack` with `loaderPackage = null` rejects NeoForge 26.3 pinned against Minecraft 26.2.
    # Why it is important: Launchers fetch whatever loader version is written into `modrinth.index.json`, which will not exist or won't run on 26.2.
    # What it prevents: Broken Modrinth manifests pointing launchers at nonexistent or wrong-version loader builds.
    assert cannotBuild externalWrongNeoForgeForMc.mrpack;

    # What this checks: Unverified `files` entries aimed directly at asset/mod directories (and Config Manager's paths) are rejected.
    # Why it is important: All shipped assets and mods must flow through manifest verification and format checks.
    # What it prevents: Unverified files sneaking into mods/, datapacks/, resourcepacks/, or shaderpacks/.
    assert lib.all
      (
        path:
        let
          badPack = emptyPack.extendModules { modules = [ { files.${path}.text = "unverified"; } ]; };
        in
        cannotBuild badPack.zip
      )
      [
        "datapacks/extra.zip"
        "resourcepacks/extra.zip"
        "shaderpacks/extra.zip"
        "config/modpack_defaults/datapacks/extra.zip"
        "config/modpack_defaults/config/modpack_defaults/mods/extra.jar"
      ];

    # What this checks: Injecting `mods/extra.jar` via `files` is rejected on both `.server` and `.mrpack`.
    # Why it is important: `mods/` must only contain verified packages tracked in symlinks and the manifest.
    # What it prevents: Unverified jars bypassing mod verification in server directories or client archives.
    assert lib.all cannotBuild [
      packWritingIntoModsFolder.server
      packWritingIntoModsFolder.mrpack
    ];

    # What this checks: `files.nix` rejects invalid path segments, nested Config Manager paths,
    # misplaced `fabric_loader_dependencies.json`, server-reserved paths, missing/multiple file sources,
    # and unknown extensions without an explicit `format`.
    # Why it is important: `files.nix` is the single boundary preventing path traversal, ambiguous sources,
    # and broken generated configs across all modpack formats.
    # What it prevents: Silent config corruption or path-validation regressions when refactoring `files.nix`.
    assert lib.all
      (
        badFiles:
        let
          badPack = emptyPack.extendModules { modules = [ { files = badFiles; } ]; };
        in
        cannotBuild badPack.zip
      )
      [
        { "../escape.txt".text = "bad"; }
        { "config//empty-segment.txt".text = "bad"; }
        { "config/./dot.txt".text = "bad"; }
        { "config/modpack_defaults/modpack_defaults/nested.txt".text = "bad"; }
        { "config/modpack_defaults/config/modpack_defaults/nested.txt".text = "bad"; }
        { "config/modpack_defaults/config/fabric_loader_dependencies.json".text = "{}"; }
        { "config/missing-source.txt" = { }; }
        {
          "config/both-sources.json" = {
            text = "{}";
            settings.enabled = true;
          };
        }
        { "config/unknown.cfg".settings.enabled = true; }
      ];
    assert lib.all
      (
        path:
        let
          badPack = emptyPack.extendModules {
            modules = [
              {
                files.${path} = {
                  side = "server";
                  text = "bad";
                };
              }
            ];
          };
        in
        cannotBuild badPack.server
      )
      [
        "loader/extra.jar"
        ".minecraftpkgs-links.json"
      ];

    # What this checks: `lib/mkMod.nix` exposes matching flat/nested derivations and correct `lockTarget` / `lockInfo`
    # wiring for independent multi-loader builds (`lithium`), universal shared builds (`zoomify`),
    # multi-jar shared builds (`controlify`), and prebuilt wrappers (`naturalist`).
    # Why it is important: `scripts/lock-mod.py` and flat/nested flake consumers rely on these exact attributes.
    # What it prevents: Regressions in mod matrix assembly, shared build deduplication, or prebuilt handling.
    assert producesSameBuild mods.packages.lithium-fabric-26_3 lithiumFabric;
    assert producesSameBuild mods.packages.lithium-neoforge-26_3 lithiumNeoForge;
    assert !(lithiumFabric ? lockTarget) && (lithiumFabric ? lockInfo);
    assert producesSameBuild zoomifyFabric.lockTarget zoomifyNeoForge.lockTarget;
    assert producesSameBuild zoomifyFabric.lockInfo zoomifyNeoForge.lockInfo;
    assert producesSameBuild zoomifyFabric zoomifyNeoForge;
    assert producesSameBuild controlifyFabric.lockTarget controlifyNeoForge.lockTarget;
    assert producesSameBuild controlifyFabric.lockInfo controlifyNeoForge.lockInfo;
    assert !(producesSameBuild controlifyFabric controlifyNeoForge);
    assert !(naturalistFabric ? lockInfo) && !(naturalistFabric ? lockTarget);
    assert
      naturalistFabric.meta.purpose == [
        "client"
        "server"
      ];
    # Precedence check: mcCommon overrides globalCommon, and loaderCfg overrides mcCommon.
    assert precedenceFabric.version == "from-mc";
    assert precedenceFabric.purpose == [ "client" ];
    assert precedenceFabric.gradleFlags == [ "-Ploader" ];
    assert precedenceNeoForge.version == "from-mc";
    assert precedenceNeoForge.gradleFlags == [ "-Pmc" ];

    # What this checks: When fabric-api is removed from serverMods, only server-relevant symlinks (`config/server defaults.txt`,
    # `mods`, `motd.txt`) exist in `.server.symlinks` (and client-only `client file.txt` is absent).
    # Why it is important: `pack.server.symlinks` can be dropped straight into `nix-minecraft` server definitions.
    # What it prevents: Client-only config files appearing on dedicated servers.
    assert
      builtins.attrNames serverWithoutFabric.server.symlinks == [
        "config/server defaults.txt"
        "mods"
        "motd.txt"
      ];

    # --- 2. Built archive contents, manifests, and server runner tests ---

    runCommand "modpack-test"
      {
        nativeBuildInputs = [
          pkgs.unzip
          pkgs.jq
          pkgs.python3
        ];
      }
      ''
        set -euo pipefail

        fail() { echo "TEST FAILED: $*" >&2; exit 1; }

        expect_content() {
          local file="$1" expected="$2"
          [ -f "$file" ] || fail "missing file: $file"
          local actual
          actual=$(cat "$file")
          [ "$actual" = "$expected" ] || fail "expected '$file' to contain '$expected', got '$actual'"
        }

        expect_line() {
          local file="$1" line="$2"
          grep -Fxq "$line" "$file" || fail "expected line '$line' in $file"
        }

        expect_zip_line() {
          local zip_dir="$1" entry="$2" line="$3"
          unzip -p "$zip_dir"/*.zip "$entry" | grep -Fxq "$line" || fail "expected line '$line' in $zip_dir ($entry)"
        }

        # What this checks: Removing `fabric-api` via `serverMods` does NOT remove `debugify` from the client `.mrpack`,
        # so client-only configs ("client file.txt" with a space in its name) still land in `overrides/`.
        # Why it is important: `mods` vs `clientMods` vs `serverMods` must affect only their intended side.
        # What it prevents: Removing a shared mod on one side accidentally deleting its config on the other side.
        unzip -q ${serverWithoutFabric.mrpack}/*.mrpack -d mrpack_out
        expect_content "mrpack_out/overrides/config/with spaces/client file.txt" client
        expect_content mrpack_out/overrides/config/shared.txt shared

        # What this checks: `.mrpack` `versionId` starts with `1+` (autoVersion content hash) and changes when loaderVersion changes.
        # Why it is important: Launchers use `versionId` to detect pack updates; content-hash suffixes ensure config changes bump it.
        # What it prevents: Launchers refusing to update a pack because versionId didn't change after settings changed.
        jq -e '.versionId | startswith("1+")' mrpack_out/modrinth.index.json >/dev/null
        defaultId=$(unzip -p ${emptyPack.mrpack}/*.mrpack modrinth.index.json | jq -r .versionId)
        unzip -p ${wrongLoaderVersion.mrpack}/*.mrpack modrinth.index.json |
          jq -e --arg old "$defaultId" '.dependencies["fabric-loader"] == "0.0.1" and .versionId != $old' >/dev/null

        # What this checks: Resource packs are placed in `resourcepacks/`, added to `options.txt` `resourcePacks`, and
        # Mod Menu Helper's approved incompatible format 104 adds ONLY its installed filename to `incompatibleResourcePacks`.
        # Why it is important: Modern Minecraft refuses to enable packs declaring format 104 unless listed in incompatibleResourcePacks.
        # What it prevents: Mod Menu Helper silently disabled on launch, or wrong filenames in options.txt.
        mkdir resource_test && cd resource_test && unzip -q ${packWithSingleResourcePackAndHelper.zip}/*.zip && cd ..
        test -f resource_test/minecraft/resourcepacks/single.zip || fail "single.zip missing from resourcepacks/"
        helper=$(basename resource_test/minecraft/resourcepacks/mod-menu-helper-*.zip)
        grep '^resourcePacks:' resource_test/minecraft/options.txt | cut -d: -f2- |
          jq -e --arg helper "file/$helper" 'contains([$helper,"file/single.zip"])' >/dev/null || fail "resourcePacks missing expected zips"
        grep '^incompatibleResourcePacks:' resource_test/minecraft/options.txt | cut -d: -f2- |
          jq -e --arg helper "file/$helper" '. == [$helper]' >/dev/null || fail "incompatibleResourcePacks wrong"

        # What this checks: Manifests honestly report license status (`free = null` for unknown, `free = false` for unfree assets)
        # and include consumer dependencies and asset keys consistently.
        # Why it is important: Manifest license fields drive automated redistributability audits.
        # What it prevents: Misleading `free = true` claims on packs containing unknown or unfree assets.
        jq -e '.free == null and .unknownLicenses == ["resourcepacks/single.zip"]' ${packWithSingleResourcePackAndHelper.zip.manifest} >/dev/null
        jq -e '(.mods | keys) == ["consumer"] and .free == false and (.unfreeAssets == (.assets | keys))' ${externalLoaderMissingGlobalDatapacks.mrpack.manifest} >/dev/null

        # What this checks: Generated `options.txt` uses the target Minecraft 26.3 data version (5023).
        # Why it is important: Wrong data version causes Minecraft to run datafixers on options.txt and reset settings.
        # What it prevents: Player settings being wiped on first launch by version migration.
        expect_line resource_test/minecraft/options.txt 'version:5023'

        # What this checks: Combining a directory resourcepack with multiple zips, setting activeShaderpack, and using a local
        # literal icon file (`icon = ./modpack.nix`) all export correctly into the Prism .zip.
        # Why it is important: Packs can supply multi-zip assets and non-store local icons.
        # What it prevents: Missing zips from directory packages, broken shader settings, or failed icon copies.
        unzip -q ${packWithExtraResourcesShaderAndIcon.zip}/*.zip -d combined
        cmp ${./modpack.nix} combined/pack.nix || fail "icon not copied as pack.nix"
        test -f combined/minecraft/resourcepacks/single.zip || fail "single.zip missing in combined pack"
        test -f combined/minecraft/shaderpacks/Aurora.zip || fail "Aurora.zip missing in shaderpacks/"
        expect_line combined/minecraft/config/iris.properties 'shaderPack = Aurora.zip'

        # Every resourcepack asset listed in the manifest appears in options.txt resourcePacks alongside vanilla.
        # What this checks: `options.txt`'s `resourcePacks` list matches the exact set of resourcepack files in the manifest (plus vanilla).
        # Why it is important: If a pack is in `resourcepacks/` on disk but missing from `options.txt`, players won't have it enabled.
        # What it prevents: Pack assets shipping disabled by default because `resourcePacks` drifted out of sync with disk contents.
        expected_packs=$(jq '[.assets | keys[] | select(startswith("resourcepacks/")) | sub("^resourcepacks/"; "file/")]' ${packWithExtraResourcesShaderAndIcon.zip.manifest})
        grep '^resourcePacks:' combined/minecraft/options.txt | cut -d: -f2- |
          jq -e --argjson names "$expected_packs" 'sort == (["vanilla"] + $names | sort)' >/dev/null || fail "resourcePacks does not match manifest assets"

        # What this checks: Explicitly provided `text`/`source` for `options.txt` or `iris.properties` take precedence over
        # auto-generated `activeShaderpack` and default settings.
        # Why it is important: Explicit user-supplied config files must never be clobbered by automatic defaults.
        # What it prevents: Pack's auto-generated settings overwriting a pack author's explicit config file.
        expect_zip_line ${packWithManualOptionsAndIrisOverrides.zip} minecraft/config/iris.properties 'shaderPack=manual'
        expect_zip_line ${packWithManualOptionsAndIrisOverrides.zip} minecraft/options.txt 'renderDistance:16'

        # What this checks: `diff-pack.py` reports configuration and Prism `instance.cfg` changes between two packs.
        # Why it is important: Reviewers compare pack manifests to see what changed between versions, not just mod versions.
        # What it prevents: Silent config regressions during pack updates.
        python3 ${../scripts/diff-pack.py} ${packWithSingleResourcePackAndHelper.zip.manifest} ${packWithExtraResourcesShaderAndIcon.zip.manifest} > changes
        grep -F 'options.txt: sha256:' changes >/dev/null || fail "diff-pack.py missed options.txt change"
        grep -F 'instance.cfg: sha256:' changes >/dev/null || fail "diff-pack.py missed instance.cfg change"

        # What this checks: `config/fabric_loader_dependencies.json` always goes directly in `config/` (with `"version": 1` first,
        # because Fabric Loader reads it before Config Manager starts), while normal configs go under `config/modpack_defaults/`.
        # Why it is important: If fabric_loader_dependencies.json were placed only in modpack_defaults, overrides would never apply.
        # What it prevents: Fabric Loader ignoring dependency overrides packaged with Config Manager enabled.
        unzip -p ${packWithConfigManagerAndFabricLoaderJson.zip}/*.zip minecraft/config/fabric_loader_dependencies.json |
          jq -e '.version == 1 and (keys_unsorted[0] == "version")' >/dev/null
        unzip -p ${packWithConfigManagerAndFabricLoaderJson.zip}/*.zip minecraft/config/modpack_defaults/config/default.json | jq -e '.enabled' >/dev/null

        # What this checks: `files.nix` renders TOML, Java `.properties`, and explicit `format = "colon"` settings cleanly.
        # Why it is important: Pack authors rely on structured `settings` across all supported config formats.
        # What it prevents: Silent formatting regressions in `files.nix` when rendering non-JSON formats.
        expect_zip_line ${packWithAllConfigFormats.zip} minecraft/config/sample.toml 'enabled = true'
        expect_zip_line ${packWithAllConfigFormats.zip} minecraft/config/sample.toml 'limit = 4'
        expect_zip_line ${packWithAllConfigFormats.zip} minecraft/config/sample.properties 'enableFeature = true'
        expect_zip_line ${packWithAllConfigFormats.zip} minecraft/config/sample.properties 'maxCount = 8'
        expect_zip_line ${packWithAllConfigFormats.zip} minecraft/config/custom.cfg 'flag:true'
        expect_zip_line ${packWithAllConfigFormats.zip} minecraft/config/custom.cfg 'items:["a","b"]'

        # What this checks: `lib/mkMod.nix` generates valid `lockInfo` JSON pointing at the right lockfile and stripping
        # offline-only flags (`--offline`, `-PneoForge.neoFormRuntime.launcherManifestUrl=...`) for online lock runs.
        # Why it is important: `scripts/lock-mod.py` feeds `lockInfo` directly to `gradle2nix`.
        # What it prevents: Broken lock runs caused by offline flags leaking into `lockInfo` or wrong lock destinations.
        jq -e '
          .destination == "packages/mods/lithium/locks/fabric-26_3.lock"
          and (.tasks == [":fabric:assemble"])
          and ((.flags | index("--offline")) == null)
          and (all(.flags[]; startswith("-PneoForge.neoFormRuntime.launcherManifestUrl=") | not))
        ' ${lithiumFabric.lockInfo} >/dev/null
        jq -e '
          .destination == "packages/mods/lithium/locks/neoforge-26_3.lock"
          and (.tasks == [":neoforge:assemble"])
          and ((.flags | index("--offline")) == null)
          and (all(.flags[]; startswith("-PneoForge.neoFormRuntime.launcherManifestUrl=") | not))
        ' ${lithiumNeoForge.lockInfo} >/dev/null
        jq -e '.destination == "packages/mods/zoomify/locks/neoforge-26_3.lock"' ${zoomifyFabric.lockInfo} >/dev/null

        # What this checks: Extending `modpackModules.nat` by name and overriding settings produces real built options.txt
        # with `renderDistance:12` and `graphicsPreset:"custom"`, and removing `clientMods.continuity` drops Continuity packs
        # from the `resourcePacks` list in the built archive.
        # Why it is important: Named `modpackModules.*` imports must compose into working exports, not just evaluate in memory.
        # What it prevents: Broken named imports, ignored overrides, or enabled packs for mods no longer in the pack.
        # nat enables Config Manager by default, so managed options.txt lives under config/modpack_defaults/.
        mkdir -p nat_test
        unzip -p ${natWithOverrides.zip}/*.zip minecraft/config/modpack_defaults/options.txt > nat_test/options.txt
        expect_line nat_test/options.txt 'renderDistance:12'
        expect_line nat_test/options.txt 'graphicsPreset:"custom"'
        if grep '^resourcePacks:' nat_test/options.txt | grep -F 'glass_pane_culling_fix' >/dev/null; then
          fail "Continuity glass_pane_culling_fix still enabled after removing clientMods.continuity"
        fi

        # What this checks: Path resolution and smoke-test safety guards (`tests/test_server.py`).
        # Why it is important: Prevents server.run or smoke-test.py from touching unintended folders.
        # What it prevents: Filesystem overwrites from path traversal or symlink tricks.
        python3 ${./test_server.py} ${lib.getExe emptyPack.server.run} ${../lib/modpack/helpers/smoke-test.py}

        # What this checks: `server.run` upgrades and downgrades a server directory:
        # - keeps user-modified `motd.txt` (already present locally) when the pack supplies its own motd
        # - switches `mods` symlink and server defaults to the active pack version
        # - when switching to an empty pack, removes pack-owned symlinks while leaving user's `motd.txt` intact.
        # Why it is important: `server.run` is the recommended way to host and update dedicated servers from Nix.
        # What it prevents: Upgrades wiping player edits or leaving stale pack symlinks behind.
        export JAVA_OPTS=-version
        mkdir server
        echo custom > server/motd.txt
        ${lib.getExe serverWithoutFabric.server.run} server
        test "$(readlink server/mods)" = ${serverWithoutFabric.server.symlinks.mods} || fail "serverWithoutFabric mods link wrong"

        ${lib.getExe basePack.server.run} server
        expect_content server/motd.txt custom
        expect_content "server/config/server defaults.txt" server
        test "$(readlink server/mods)" = ${basePack.server.symlinks.mods} || fail "basePack mods link wrong"
        cmp server/config/shared.txt ${
          basePack.server.symlinks."config/shared.txt"
        } || fail "shared.txt not linked correctly"

        ${lib.getExe emptyPack.server.run} server
        test "$(find server -type l -printf '%P\n')" = mods || fail "stale symlinks remained after switching to empty pack"
        expect_content server/motd.txt custom

        # What this checks: Pre-existing symlinks pointing to local files (user's own config/motd) are left alone and their
        # contents preserved during a pack upgrade.
        # Why it is important: Server admins often symlink custom configs from elsewhere on disk.
        # What it prevents: Pack runner overwriting user-owned symlink targets.
        mkdir -p custom/config
        ln -s ${userOwnedConfigFile}/config/shared.txt custom/config/shared.txt
        ln -s ${pkgs.writeText "custom-motd" "mine"} custom/motd.txt
        ${lib.getExe basePack.server.run} custom
        expect_content custom/motd.txt mine
        expect_content custom/config/shared.txt local

        # What this checks: Running `server.run` on a directory with a non-empty `mods/` folder that the runner didn't create
        # refuses to run instead of mixing or deleting files.
        # Why it is important: Protects existing hand-built servers from having their mods folder mangled on first run.
        # What it prevents: Accidental deletion or corruption of an existing server's mods.
        mkdir -p existing/mods
        echo mine > existing/mods/local.jar
        if ${lib.getExe basePack.server.run} existing 2>existing.err; then
          fail "server.run should refuse an unmanaged non-empty mods/ directory"
        fi
        test "$(ls -A existing)" = mods || fail "unexpected files added to refused directory"
        expect_content existing/mods/local.jar mine

        touch "$out"
      '';
}
