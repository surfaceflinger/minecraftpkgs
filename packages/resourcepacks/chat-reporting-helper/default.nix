{ fetchFromGitHub, lib }:

{
  common = {
    license = lib.licenses.mit;
  };

  versions."26.3" = {
    version = "unstable-2026-12-08";
    src = fetchFromGitHub {
      owner = "Fabulously-Optimized";
      repo = "fabulously-optimized";
      rev = "c8fb445aa5eea34ff13e1c0bec3a053ce4624726"; # unstable-2026-12-08: main
      hash = "sha256-WyFusAP58BZHtI7vwuq53kEX1IxYqMIJ9fGMr947z/w=";
    };
    subdir = "Resource Packs/Chat Reporting Helper";
  };
}
