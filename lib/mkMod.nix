{
  lib,
  callPackage,
  loaders,
  prebuiltBuilder,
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
                  lockFile = sharedCfg.lockFile or (modDir + "/locks/${sharedLoader}-${mcSlug}.lock");
                in
                loaders.${sharedLoader} (sharedCfg // { inherit pname minecraftVersion lockFile; })
              else
                null;
          in
          lib.mapAttrsToList (
            loader: loaderCfg:
            let
              merged = globalCommon // mcCommon // loaderCfg;
              lockFile = merged.lockFile or (modDir + "/locks/${loader}-${mcSlug}.lock");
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
                in
                built.overrideAttrs (old: {
                  passthru = (old.passthru or { }) // lib.optionalAttrs (lockTarget != null) { inherit lockTarget; };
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
