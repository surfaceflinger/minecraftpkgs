{
  lib,
  callPackage,
  jq,
  mojang,
  mkReproZip,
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
          packFileName = "${pname}-${version}.zip";
          allowIncompatible = merged.allowIncompatible or false;
          postPatch = merged.postPatch or "";
          drv =
            runCommand "${pname}-${kindSingular}-${version}"
              {
                inherit pname version;
                passthru = { inherit packFileName allowIncompatible; };
                nativeBuildInputs = [
                  jq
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
                ${lib.optionalString (merged ? licenseFile) ''
                  cp "${src}/${merged.licenseFile}" "$work/"
                ''}
                chmod -R u+w "$work"
                cd "$work"
                ${postPatch}
                unzip -p ${(mojang.getVersion minecraftVersion).clientJar} version.json | jq -e \
                  --slurpfile meta pack.mcmeta --arg kind ${
                    if kind == "resourcepacks" then "resource" else "data"
                  } \
                  --argjson allow ${lib.boolToString allowIncompatible} -f ${./helpers/check-pack-format.jq} >/dev/null
                ${mkReproZip "$out/share/minecraft/${kind}/${packFileName}"}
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
