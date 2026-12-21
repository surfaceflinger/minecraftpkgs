{ fetchFromGitHub, lib }:

{
  common = {
    license = lib.licenses.cc0;
    purpose = [ "client" ];
  };

  versions."26.3".loaders.fabric = {
    version = "2.0.0";
    buildMinecraftVersion = "26.1";
    src = fetchFromGitHub {
      owner = "JackFredMods";
      repo = "MoreChatHistory";
      rev = "e9150b5ffa3d7ef680ed9eceb2b8415afd893fc2"; # 2.0.0: no tags
      hash = "sha256-ibDqThsSJOXOxZmhljh8YpnifM9OVZYlFaJt+DkSQ+s=";
    };
    postPatch = ''
      sed -i 's/"''${version}"/"2.0.0"/' src/client/resources/fabric.mod.json
    '';
  };
}
