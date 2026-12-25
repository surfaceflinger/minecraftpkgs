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
    common.version = "3.0.0-pre218";

    loaders = {
      fabric.prebuilt = {
        src = fetchurl {
          url = "https://cdn.modrinth.com/data/oLS8HdJ1/versions/C2EcY1bO/StreamsReflowing-26.3-fabric-3.0.0-pre218.jar";
          hash = "sha256-baw+5a5CGji7Ouh9nuQISGj8mK6e4HqIiRLGipMT6p0=";
        };
        name = "StreamsReflowing-26.3-fabric-3.0.0-pre218.jar";
      };

      neoforge.prebuilt = {
        src = fetchurl {
          url = "https://cdn.modrinth.com/data/oLS8HdJ1/versions/FQN1rwnC/StreamsReflowing-26.3-neoforge-3.0.0-pre218.jar";
          hash = "sha256-yYL6QE/mosNm87TG6H8dhyN3KcwutpAPmKbYsdJm+BQ=";
        };
        name = "StreamsReflowing-26.3-neoforge-3.0.0-pre218.jar";
      };
    };
  };
}
