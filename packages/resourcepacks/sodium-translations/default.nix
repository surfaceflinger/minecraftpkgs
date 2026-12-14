{ fetchFromGitHub, lib }:

{
  common = {
    license = lib.licenses.mit;
  };

  versions."26.3" = {
    version = "9.4.0";
    src = fetchFromGitHub {
      owner = "Madis0";
      repo = "sodium-fabric-translations";
      rev = "v9.4.0";
      hash = "sha256-yRYbfdgrgb8b17z6BpiwYb3MpepnDKPYQgvbnSqWXUc=";
    };
    subdir = "Sodium Translations";
  };
}
