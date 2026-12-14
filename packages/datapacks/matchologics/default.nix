{ fetchurl, lib }:

{
  common = {
    license = lib.licenses.cc-by-nc-sa-40;
  };

  versions."26.3" = {
    version = "1.2";
    src = fetchurl {
      url = "https://raw.githubusercontent.com/bungasynek/Synek-s-Datapacks/1d00b6748cc4d7d49f195b055cce9c3764f3abb6/Matchologics/Matchologics.zip";
      hash = "sha256-sFY+YooLGnOzG/O59VvKPmEJeLdoxEuNeEVE1o0ZmY4=";
    };
  };
}
