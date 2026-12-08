{
  lib,
  callPackage,
  runCommand,
  zip,
}:
kind: assetsDir:

let
  kindSingular = lib.removeSuffix "s" kind;
  assetDirs = lib.filterAttrs (_: type: type == "directory") (builtins.readDir assetsDir);

  entries = lib.concatLists (
    lib.mapAttrsToList (
      assetName: _:
      let
        assetDir = assetsDir + "/${assetName}";
        spec = callPackage assetDir { };
        pname = spec.pname or assetName;
        globalCommon = spec.common or { };
      in
      lib.mapAttrsToList (
        minecraftVersion: cfg:
        let
          merged = globalCommon // cfg;
          mcSlug = builtins.replaceStrings [ "." ] [ "_" ] minecraftVersion;
          inherit (merged) version;
          inherit (merged) src;
          subdir = merged.subdir or ".";
          postPatch = merged.postPatch or "";
          drv =
            runCommand "${pname}-${kindSingular}-${version}.zip"
              {
                inherit pname version;
                nativeBuildInputs = [ zip ];
                meta = {
                  description = "${pname} ${kindSingular} for Minecraft ${minecraftVersion}";
                  inherit (merged) license;
                };
              }
              ''
                if [ -d "${src}" ]; then
                  work=$(mktemp -d)
                  cp -r "${src}/${subdir}/." "$work/"
                  chmod -R u+w "$work"
                  cd "$work"
                  ${postPatch}
                  find . -exec touch -d '@315532800' {} +
                  TZ=UTC find . -type f | LC_ALL=C sort | sed 's|^\./||' | zip -q -X -@ "$out"
                else
                  cp "${src}" "$out"
                fi
              '';
        in
        {
          flat = lib.nameValuePair "${pname}-${kindSingular}-${mcSlug}" drv;
          nested.${minecraftVersion}.${kind}.${pname} = drv;
        }
      ) spec.versions
    ) assetDirs
  );
in
{
  packages = builtins.listToAttrs (map (e: e.flat) entries);
  legacyPackages = lib.foldl' lib.recursiveUpdate { } (map (e: e.nested) entries);
}
