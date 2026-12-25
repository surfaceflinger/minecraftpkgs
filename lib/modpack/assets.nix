{
  lib,
  callPackage,
  check-mod-versions,
  formats,
  python3,
  runCommand,
}:

let
  renderFile = callPackage ./files.nix { };
  json = formats.json { };
  verifier = lib.fileset.toSource {
    root = ./helpers;
    fileset = lib.fileset.unions [
      ./helpers/verify-modpack.py
      ./helpers/dependencies.py
    ];
  };

  packFileName =
    pkg:
    let
      name = pkg.packFileName or pkg.name or (baseNameOf (toString pkg));
    in
    assert lib.assertMsg (baseNameOf name == name) "invalid pack filename '${name}'";
    name + lib.optionalString (!lib.hasSuffix ".zip" name) ".zip";

  packageInfo =
    pkg:
    let
      licenses = lib.toList (pkg.meta.license or [ ]);
      names = map (l: l.spdxId or l.shortName or l.fullName or "unknown") licenses;
    in
    {
      dir = "${pkg}";
      license = if names == [ ] then "unknown" else lib.concatStringsSep " & " names;
      free =
        if lib.any (l: !(l.free or true)) licenses then
          false
        else if licenses == [ ] || lib.any (l: !(l ? free)) licenses then
          null
        else
          true;
    };

  presentPackages = set: builtins.filter (v: v != null) (builtins.attrValues set);

  mkManifest =
    cfg: loader: side: selection:
    let
      isClient = side == "client";
      usesFabricVerifier = builtins.elem cfg.loader [
        "fabric"
        "ornithe"
        "ploceus"
      ];

      renderedFiles = lib.mapAttrs (
        path: file:
        let
          isManaged =
            isClient
            && cfg.configManager.enable
            && selection.mods ? configmanager
            && file.managed
            && path != "config/fabric_loader_dependencies.json";
          destination = lib.optionalString isManaged "config/modpack_defaults/" + path;
        in
        {
          inherit destination;
          source = renderFile cfg side destination file;
        }
      ) selection.files;

      shouldVerify =
        cfg.verify.enable
        && (selection.mods != { } || renderedFiles ? "config/fabric_loader_dependencies.json");

      assets = {
        inherit (selection) datapacks;
      }
      // lib.optionalAttrs isClient {
        resourcepacks = presentPackages cfg.resourcepacks;
        shaderpacks = presentPackages cfg.shaderpacks;
      };

      spec = json.generate "${cfg.pname}-${side}-verify.json" {
        inherit (cfg)
          name
          version
          minecraftVersion
          loader
          loaderVersion
          ;
        inherit side;
        files = renderedFiles;
        inherit (cfg.verify) ignoreMissing;
        noVerify = !cfg.verify.enable;
        loaderDir = lib.optionalString (
          shouldVerify
          && loader != null
          && builtins.elem cfg.loader [
            "fabric"
            "neoforge"
          ]
        ) "${loader}/share/java";
        overrides = renderedFiles."config/fabric_loader_dependencies.json".source or "";
        packages = map packageInfo (builtins.attrValues selection.mods);
        assets = lib.mapAttrs (
          _:
          map (
            pkg:
            packageInfo pkg
            // {
              version = pkg.version or null;
              file = packFileName pkg;
            }
          )
        ) assets;
      };
    in
    runCommand "${cfg.pname}-${side}-manifest-${cfg.version}.json"
      {
        outputs = [
          "out"
          "payload"
        ];
        meta.outputsToInstall = [ "out" ];
        nativeBuildInputs = [
          python3
        ]
        ++ lib.optional shouldVerify (
          if usesFabricVerifier then check-mod-versions.fabric else check-mod-versions.neoforge
        );
      }
      ''
        python3 ${verifier}/verify-modpack.py --spec ${spec} --manifest-out "$out" --payload "$payload"
      '';
in
{
  inherit packFileName mkManifest;
}
