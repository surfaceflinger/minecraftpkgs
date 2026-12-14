{ fetchFromGitHub, lib }:

{
  common = {
    license = lib.licenses.mit;
    purpose = [ "client" ];
    fabricApiVersion = "0.166.2+26.3";
  };

  versions."26.3" = {
    common = {
      version = "0.8.0+26.4";
      src = fetchFromGitHub {
        owner = "PinkGoosik";
        repo = "visuality";
        tag = "0.8.0+26.4";
        hash = "sha256-hPhPYsfkcMZeuAyAPLOxwrM3eEGSnuM0ZRwuNXUv9Tk=";
      };
    };

    loaders.fabric = {
      postPatch = ''
        sed -i \
          -e 's/^minecraft_version = .*/minecraft_version = 26.3/' \
          -e 's/^fabric_api = .*/fabric_api = 0.166.2+26.3/' \
          -e 's/^cloth_config = .*/cloth_config = 26.3.158/' \
          -e 's/^modmenu_version = .*/modmenu_version = 21.0.0-beta.1/' \
          gradle.properties
      '';
    };
  };
}
