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
    common.version = "0.19.8.5-26.3-refabricated";

    loaders.fabric.prebuilt = {
      src = fetchurl {
        url = "https://cdn.modrinth.com/data/YttyNOFA/versions/6FuNH4o1/culturaldelights-26.3-0.19.8.5-refabricated.jar";
        hash = "sha256-Tj9sLU+E1AysP5deGwlgzJEHrm0MooliCA+edCec6DI=";
      };
      name = "culturaldelights-26.3-0.19.8.5-refabricated.jar";
    };
  };
}
