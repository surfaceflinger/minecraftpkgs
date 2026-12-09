{ fetchurl, lib }:

let
  jar = fetchurl {
    url = "https://cdn.modrinth.com/data/NCKpPR0Z/versions/vt145UCJ/Ecologics-NeoFab-26.3-2.7.3.jar";
    hash = "sha256-fJboSyoyDjOJ0aWj3MO2/oH/WxJkQHYm5elZpyKTwL8=";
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
    common.version = "2.7.3";

    loaders = {
      fabric.prebuilt = {
        src = jar;
        name = "Ecologics-NeoFab-26.3-2.7.3.jar";
      };

      neoforge.prebuilt = {
        src = jar;
        name = "Ecologics-NeoFab-26.3-2.7.3.jar";
      };
    };
  };
}
