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
    common.version = "26.3-6.9.2";

    loaders = {
      fabric.prebuilt = {
        src = fetchurl {
          url = "https://cdn.modrinth.com/data/3qAYkBMB/versions/uZtp0rQ5/polytone-26.3-6.9.2-fabric.jar";
          hash = "sha256-WxetYAK/tHjjONT3ixQeSxLGF2smq87vv/iRTnMPGCc=";
        };
        name = "polytone-26.3-6.9.2-fabric.jar";
      };

      neoforge.prebuilt = {
        src = fetchurl {
          url = "https://cdn.modrinth.com/data/3qAYkBMB/versions/o2lHVn1c/polytone-26.3-6.9.2-neoforge.jar";
          hash = "sha256-XFRhN02OIpwUH7ZYGTCOFqfmUMWPG/gRmDGbQ66JxcM=";
        };
        name = "polytone-26.3-6.9.2-neoforge.jar";
      };
    };
  };
}
