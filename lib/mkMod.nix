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
          in
          lib.mapAttrsToList (
            loader: loaderCfg:
            let
              merged = globalCommon // mcCommon // loaderCfg;
              lockFile = merged.lockFile or (modDir + "/locks/${loader}-${mcSlug}.lock");
              drv =
                let
                  built =
                    if merged ? prebuilt then
                      prebuiltBuilder (merged // { inherit pname; })
                    else
                      loaders.${loader} (merged // { inherit pname minecraftVersion lockFile; });
                in
                built.overrideAttrs (old: {
                  passthru =
                    (old.passthru or { }) // lib.optionalAttrs (spec ? lockTarget) { inherit (spec) lockTarget; };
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
