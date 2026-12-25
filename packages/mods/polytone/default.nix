{ fetchurl }:

{
  common = {
    license = {
      fullName = "Supplementaries Team License Version 1.6";
      shortName = "Supplementaries-Team-1.6";
      url = "https://github.com/MehVahdJukaar/polytone/blob/26.3/LICENSE.md";
      free = false;
    };
    purpose = [ "client" ];
  };

  # Source depends on unpublished private/local artifacts (hollowpoint:nexp:1.2.1, nautilus_studio 26.3); see docs/devel/PrebuiltSources.md.
  versions."26.3" = {
    common.version = "26.3-6.9.1";

    loaders = {
      fabric.prebuilt = {
        src = fetchurl {
          url = "https://cdn.modrinth.com/data/3qAYkBMB/versions/yAdrA45K/polytone-26.3-6.9.1-fabric.jar";
          hash = "sha256-LVzUOvhaASW3HSVw1yt1YLP20Ef8mQQHmdcqDc8C9OY=";
        };
        name = "polytone-26.3-6.9.1-fabric.jar";
      };

      neoforge.prebuilt = {
        src = fetchurl {
          url = "https://cdn.modrinth.com/data/3qAYkBMB/versions/RkSQFxwx/polytone-26.3-6.9.1-neoforge.jar";
          hash = "sha256-MlG38lAV8fKm+QReZzrp9XM9zMkAP96cr237QVtZRQ4=";
        };
        name = "polytone-26.3-6.9.1-neoforge.jar";
      };
    };
  };
}
