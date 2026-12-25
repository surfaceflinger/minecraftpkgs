{
  lib,
  coreutils,
  jdk25,
  mkNeoForgeServerRuntime,
  mkReproZip,
  mojang,
  python3,
  runCommand,
  unzip,
  writeShellApplication,
  zip,
  cfg,
  datapacks,
  expectDatapacks,
  files,
  manifest,
}:

let
  loader = cfg.loaderPackage;
  fabric = cfg.loader == "fabric" && loader ? runtimeLibs;
  neoforge = cfg.loader == "neoforge" && loader ? offlineRepo;

  minecraft =
    runCommand "minecraft-server-unpacked-${cfg.minecraftVersion}" { nativeBuildInputs = [ unzip ]; }
      ''
        unzip -q ${(mojang.getVersion cfg.minecraftVersion).serverJar}
        mkdir -p "$out/libs"
        cp "META-INF/versions/${cfg.minecraftVersion}/server-${cfg.minecraftVersion}.jar" "$out/server.jar"
        find META-INF/libraries -name '*.jar' -exec cp {} "$out/libs/" \;
      '';

  symlinks = {
    mods = "${server}/mods";
  }
  // lib.optionalAttrs (datapacks != [ ]) { datapacks = "${server}/datapacks"; }
  // lib.genAttrs files (path: "${server}/${path}");

  run = writeShellApplication {
    name = "run-${cfg.pname}-server";
    runtimeInputs = [ coreutils ];
    text = ''
      dir="''${1:-server-data}"
      if [ $# -gt 0 ]; then shift; fi
      [[ "$dir" == /* ]] || dir="./$dir"
      mkdir -p -- "$dir"
      cd -P -- "$dir"

      ${python3}/bin/python3 -I ${./helpers/link-server.py} ${server} ${lib.escapeShellArgs (builtins.attrNames symlinks)}

      # shellcheck disable=SC2086
      exec ${jdk25}/bin/java ''${JAVA_OPTS:-} ${
        if fabric then
          ''
            -Dfabric.gameJarPath="${minecraft}/server.jar" \
            -cp "${loader}/share/java/*:${loader.runtimeLibs}/*:${minecraft}/libs/*:${minecraft}/server.jar" \
            net.fabricmc.loader.impl.launch.knot.KnotServer''
        else
          "@${mkNeoForgeServerRuntime loader cfg.minecraftVersion}/args.txt"
      } --nogui "$@"
    '';
  };

  smokeTest = runCommand "${cfg.pname}-smoke-test-${cfg.version}" { } ''
    mkdir -p "$out"
    ${lib.optionalString expectDatapacks ''
      for pack in ${server}/datapacks/*.zip; do
        set -- "$@" --expect-datapack "''${pack##*/}"
      done
    ''}
    ${python3}/bin/python3 -I ${./helpers/smoke-test.py} \
      --runner ${lib.getExe run} \
      --workdir "$PWD/server" \
      --log-out "$out/smoke.log" "$@"
  '';

  server =
    runCommand "${cfg.pname}-server-${cfg.version}"
      {
        pname = "${cfg.pname}-server";
        inherit (cfg) version;
        meta.description = "${cfg.name} server pack for Minecraft ${cfg.minecraftVersion}";
        passthru = {
          inherit loader manifest symlinks;
          zip = serverZip;
        }
        // lib.optionalAttrs (fabric || neoforge) { inherit run smokeTest; };
      }
      ''
        cp -r ${manifest.payload} "$out"
        chmod u+w "$out"
        mkdir "$out/loader"
        shopt -s failglob
        for jar in ${loader}/share/java/*.jar; do
          test -f "$jar" && test -s "$jar" || exit 1
          ln -s "$jar" "$out/loader/"
        done
      '';

  serverZip =
    runCommand "${cfg.pname}-server-zip-${cfg.version}"
      {
        pname = "${cfg.pname}-server-zip";
        inherit (cfg) version;
        nativeBuildInputs = [ zip ];
        meta.description = "${cfg.name} server archive for Minecraft ${cfg.minecraftVersion}";
      }
      ''
        work=$(mktemp -d)
        cp -rL "${server}/." "$work/"
        chmod -R u+w "$work"
        ${mkReproZip "$out/${cfg.pname}-server-${cfg.version}.zip"}
      '';
in
server
