{ fetchurl, lib }:

{
  common = {
    # Source needs the app-common-config branch jar; see docs/CrashAssistant.md.
    license = lib.licenses.unfree // {
      fullName = "KostromDan's Modded Minecraft License 1.1.3";
      url = "https://github.com/KostromDan/Crash-Assistant/blob/26.2/LICENSE.md";
    };
    purpose = [ "client" ];
  };

  versions."26.3" = {
    common.version = "1.11.14";

    loaders = {
      fabric.prebuilt = {
        src = fetchurl {
          url = "https://cdn.modrinth.com/data/ix1qq8Ux/versions/alR3tamq/CrashAssistant-fabric-26.2-26.3-1.11.14.jar";
          hash = "sha256-3Xbr/rvMPZRXx7ejdQnvWusNae3DIwYKj8fDG41vl90=";
        };
        name = "CrashAssistant-fabric-26.2-26.3-1.11.14.jar";
      };

      neoforge.prebuilt = {
        src = fetchurl {
          url = "https://cdn.modrinth.com/data/ix1qq8Ux/versions/b1ry6azL/CrashAssistant-neoforge-26.2-26.3-1.11.14.jar";
          hash = "sha256-D3US2TyANedbRaMuLQrKkbdr/X/Q7c6g+T8Jotgi1ds=";
        };
        name = "CrashAssistant-neoforge-26.2-26.3-1.11.14.jar";
      };
    };
  };
}
