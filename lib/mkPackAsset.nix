{
  lib,
  callPackage,
  runCommand,
  unzip,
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
            runCommand "${pname}-${kindSingular}-${version}"
              {
                inherit pname version;
                nativeBuildInputs = [
                  unzip
                  zip
                ];
                meta = {
                  description = "${pname} ${kindSingular} for Minecraft ${minecraftVersion}";
                  inherit (merged) license;
                };
              }
              ''
                work=$(mktemp -d)
                if [ -d "${src}" ]; then
                  cp -r "${src}/${subdir}/." "$work/"
                else
                  unzip -q "${src}" -d "$work"
                fi
                chmod -R u+w "$work"
                cd "$work"
                ${postPatch}
                find . -exec touch -d '@315532800' {} +
                outFile="$out/share/minecraft/${kind}/${pname}-${version}.zip"
                mkdir -p "$(dirname "$outFile")"
                TZ=UTC find . -type f | LC_ALL=C sort | sed 's|^\./||' | zip -q -X -@ "$outFile"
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
