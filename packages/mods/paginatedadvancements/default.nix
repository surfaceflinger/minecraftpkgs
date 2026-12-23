{
  fetchFromGitHub,
  lib,
  runCommand,
}:

let
  fabricSrc = fetchFromGitHub {
    owner = "DaFuqs";
    repo = "PaginatedAdvancements";
    rev = "f5eb9075936c7e3daee57c6cb10597d2a6745178"; # 2.9.0+26.3: 26.3-fabric head, no tag
    hash = "sha256-j5hA3FCnOx1DLfgefHhKa9qoc2oidIjusHQoriba9Fk=";
  };
  neoforgeSrc = fetchFromGitHub {
    owner = "DaFuqs";
    repo = "PaginatedAdvancements";
    rev = "316daf55cfe49511a58a96db393e0dbb476bff1f"; # 2.9.0+26.3: 26.3-neoforge head, patched to match 2.9.0+26.3
    hash = "sha256-PFq+hYBf8FVDFgOeU7tkuYwimCOs4MmvCvGv2z0htno=";
  };
in
{
  common = {
    license = lib.licenses.mit;
    purpose = [ "client" ];
  };

  versions."26.3" = {
    common.version = "2.9.0+26.3";

    loaders = {
      fabric.src = fabricSrc;

      neoforge = {
        src = runCommand "paginatedadvancements-neoforge-src" { } ''
          cp -r ${neoforgeSrc} "$out"
          # Only the Fabric branch has the 26.3 advancement UI.
          client=src/main/java/de/dafuqs/paginatedadvancements/client
          chmod -R u+w "$out/$client"
          cp ${fabricSrc}/"$client"/*.java "$out/$client/"
        '';
        withNeoGradleCache = true;
        licenseFiles = [ "LICENSE" ];
        patches = [ ./patches/neoforge.patch ];
      };
    };
  };
}
