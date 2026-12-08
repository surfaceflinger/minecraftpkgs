{ fetchFromGitHub, lib }:

{
  common = {
    license = lib.licenses.mit;
  };

  versions."26.3" = {
    version = "9.3.0";
    src = fetchFromGitHub {
      owner = "Madis0";
      repo = "sodium-fabric-translations";
      rev = "v9.3.0";
      hash = "sha256-neToBWByuArn96jG8GAnSd8CLHL2GNy+1giUkneaDaU=";
    };
    subdir = "Sodium Translations";
  };
}
