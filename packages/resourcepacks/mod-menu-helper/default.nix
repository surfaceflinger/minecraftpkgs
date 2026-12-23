{ fetchFromGitHub, lib }:

{
  common = {
    license = lib.licenses.bsd3;
  };

  versions."26.3" = {
    version = "unstable-2026-12-21";
    src = fetchFromGitHub {
      owner = "Fabulously-Optimized";
      repo = "fabulously-optimized";
      rev = "37c39656ee78ecd32d06c8accebc20d4dee96747"; # unstable-2026-12-21: main
      hash = "sha256-qqHNYArQ34Fn3ur+3quBAeF5NwmTtWZ5M14mK04AbF4=";
    };
    # The helper declares format 104 and needs explicit approval on 26.3.
    allowIncompatible = true;
    subdir = "Resource Packs/Mod Menu Helper";
  };
}
