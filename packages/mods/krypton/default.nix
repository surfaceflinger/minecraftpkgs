{ fetchFromGitHub, lib }:

{
  common = {
    license = lib.licenses.lgpl3Only;
    purpose = [
      "client"
      "server"
    ];
  };

  versions."26.3" = {
    common = {
      version = "0.3.2";
      src = fetchFromGitHub {
        owner = "astei";
        repo = "krypton";
        tag = "v0.3.2";
        hash = "sha256-EHU9rI4cb+l3cAXcXaDBjkuYFJ4PDhCueDLsmCYDK5o=";
      };
    };

    loaders.fabric = { };
  };
}
