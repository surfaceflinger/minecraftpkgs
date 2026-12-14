{ fetchurl, lib }:

{
  common = {
    license = lib.licenses.cc-by-nc-sa-40;
  };

  versions."26.3" = {
    version = "1.8.1";
    src = fetchurl {
      url = "https://raw.githubusercontent.com/bungasynek/Synek-s-Datapacks/1d00b6748cc4d7d49f195b055cce9c3764f3abb6/MatchaDelight/MatchaDelight.zip";
      hash = "sha256-h8O+Ev2ZpbS8VFXOehY4mvABd8A35Bg+3sXFcFS0BqI=";
    };
  };
}
