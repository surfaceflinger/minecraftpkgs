{ fetchurl, lib }:

{
  common = {
    license = lib.licenses.unfree;
    purpose = [
      "client"
      "server"
    ];
  };

  versions."26.3" = {
    common.version = "2.17.5";

    loaders = {
      fabric.prebuilt = {
        src = fetchurl {
          url = "https://cdn.modrinth.com/data/oLS8HdJ1/versions/NGBAwGh3/StreamsReflowing-26.3-fabric-2.17.5.jar";
          hash = "sha256-/RxzgTN3vnmIyk856LQ0+A282J/c/tqASmTZRjy9iuk=";
        };
        name = "StreamsReflowing-26.3-fabric-2.17.5.jar";
      };

      neoforge.prebuilt = {
        src = fetchurl {
          url = "https://cdn.modrinth.com/data/oLS8HdJ1/versions/cthBa6p6/StreamsReflowing-26.3-neoforge-2.17.5.jar";
          hash = "sha256-lnMV5jbmXcjuOjrgLxcZFHUSwuuzs2SCxytD90+KTgY=";
        };
        name = "StreamsReflowing-26.3-neoforge-2.17.5.jar";
      };
    };
  };
}
