{ fetchurl, lib }:

{
  common = {
    license = [
      lib.licenses.mit
      lib.licenses.unfree # resources
    ];
    purpose = [
      "client"
      "server"
    ];
  };

  versions."26.3" = {
    common.version = "2.0.7";

    loaders = {
      fabric.prebuilt = {
        src = fetchurl {
          url = "https://cdn.modrinth.com/data/F8BQNPWX/versions/4SzCjLeS/naturalist-2.0.7-fabric-26.3.jar";
          hash = "sha256-9JbNrx2C5oVd3KXAwb1nDZn3jaa3bWqz9RlZ77s9BDA=";
        };
        name = "naturalist-2.0.7-fabric-26.3.jar";
      };

      neoforge.prebuilt = {
        src = fetchurl {
          url = "https://cdn.modrinth.com/data/F8BQNPWX/versions/UXzcxSCp/naturalist-2.0.7-neoforge-26.3.jar";
          hash = "sha256-+F2IIwAkg6nSgi0v2fPLiAgJ1MLqvxzxniTWoU4odOk=";
        };
        name = "naturalist-2.0.7-neoforge-26.3.jar";
      };
    };
  };
}
