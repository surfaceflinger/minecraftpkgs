{ fetchFromGitHub, lib }:

{
  common = {
    license = lib.licenses.mit;
  };

  versions."26.3" = {
    version = "unstable-2026-12-10";
    src = fetchFromGitHub {
      owner = "Fabulously-Optimized";
      repo = "fabulously-optimized";
      rev = "896d821941d24570008c7c5285bab9785e5d6aaf"; # unstable-2026-12-10: main
      hash = "sha256-jjm/d009ztyJS5qMn6KMIzNAye6N8N+ZdCNwxTyqY1U=";
    };
    subdir = "Resource Packs/Chat Reporting Helper";
  };
}
