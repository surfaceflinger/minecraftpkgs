{ fetchurl, lib }:

let
  jar = fetchurl {
    url = "https://cdn.modrinth.com/data/NCKpPR0Z/versions/sZHbQbgI/Ecologics-NeoFab-26.3-2.7.5.jar";
    hash = "sha256-DKqnSCqAz4D+y4Iieho4hjuhiQRUD9Z64kLR4/pw0Ro=";
  };
in
{
  common = {
    license = lib.licenses.unfree;
    purpose = [
      "client"
      "server"
    ];
  };

  versions."26.3" = {
    common.version = "2.7.5";

    loaders = {
      fabric.prebuilt = {
        src = jar;
        name = "Ecologics-NeoFab-26.3-2.7.5.jar";
      };

      neoforge.prebuilt = {
        src = jar;
        name = "Ecologics-NeoFab-26.3-2.7.5.jar";
      };
    };
  };
}
