{
  lib,
  callPackage,
  gradle2nix,
  gradleJdk25,
  loaders,
  prebuiltBuilder,
  writeText,
}:
modsDir:

let
  modDirs = lib.filterAttrs (_: type: type == "directory") (builtins.readDir modsDir);

  entries = lib.concatLists (
    lib.mapAttrsToList (
      modName: _:
      let
        modDir = modsDir + "/${modName}";
        spec = callPackage modDir { };
        pname = spec.pname or modName;
        globalCommon = spec.common or { };
      in
      lib.concatLists (
        lib.mapAttrsToList (
          minecraftVersion: mcCfg:
          let
            mcCommon = mcCfg.common or { };
            mcSlug = builtins.replaceStrings [ "." ] [ "_" ] minecraftVersion;
            lockName = loader: "${mcCfg.shared.loader or loader}-${mcSlug}.lock";
            sharedBuild =
              if mcCfg ? shared then
                let
                  sharedLoader = mcCfg.shared.loader;
                  sharedCfg =
                    globalCommon
                    // mcCommon
                    // (builtins.removeAttrs mcCfg.shared [
                      "loader"
                      "jar"
                    ]);
                  lockFile = sharedCfg.lockFile or (modDir + "/locks/${lockName sharedLoader}");
                in
                loaders.${sharedLoader} (sharedCfg // { inherit pname minecraftVersion lockFile; })
              else
                null;
          in
          lib.mapAttrsToList (
            loader: loaderCfg:
            let
              merged = globalCommon // mcCommon // loaderCfg;
              lockFile = merged.lockFile or (modDir + "/locks/${lockName loader}");
              drv =
                let
                  built =
                    if sharedBuild != null then
                      let
                        jar = loaderCfg.jar or mcCfg.shared.jar;
                      in
                      prebuiltBuilder {
                        inherit pname;
                        inherit (merged) version license purpose;
                        prebuilt = {
                          src = "${sharedBuild}/share/java/${jar}";
                          name = jar;
                        };
                      }
                    else if merged ? prebuilt then
                      prebuiltBuilder (merged // { inherit pname; })
                    else
                      loaders.${loader} (merged // { inherit pname minecraftVersion lockFile; });
                  lockTarget = if sharedBuild != null then sharedBuild else spec.lockTarget or null;
                  target = if lockTarget == null then built else lockTarget;
                  lockInfo = writeText "${pname}-lock.json" (
                    builtins.toJSON {
                      destination = "packages/mods/${modName}/locks/${lockName loader}";
                      inherit (target) src postPatch;
                      tool = lib.getExe gradle2nix;
                      # The CLI needs a newer JVM than Gradle 7 can run on.
                      toolJdk = gradleJdk25;
                      buildJdk = target.buildJdk.home or target.buildJdk;
                      wrapper = target.gradle.version;
                      patches = target.patches or [ ];
                      tasks = (target.gradleBuildFlags or [ ]) ++ target.gradleInstallFlags;
                      flags = builtins.filter (
                        flag: flag != "--offline" && !lib.hasPrefix "-PneoForge.neoFormRuntime.launcherManifestUrl=" flag
                      ) target.gradleFlags;
                    }
                  );
                in
                built.overrideAttrs (old: {
                  passthru =
                    (old.passthru or { })
                    // lib.optionalAttrs (lockTarget != null) { inherit lockTarget; }
                    // lib.optionalAttrs (!(merged ? prebuilt)) { inherit lockInfo; };
                });
            in
            {
              flat = lib.nameValuePair "${pname}-${loader}-${mcSlug}" drv;
              nested.${minecraftVersion}.${loader}.${pname} = drv;
            }
          ) mcCfg.loaders
        ) spec.versions
      )
    ) modDirs
  );
in
{
  packages = builtins.listToAttrs (map (e: e.flat) entries);
  legacyPackages = lib.foldl' lib.recursiveUpdate { } (map (e: e.nested) entries);
}
