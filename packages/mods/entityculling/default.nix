{ fetchurl, lib }:

{
  common = {
    license = lib.licenses.unfree // {
      fullName = "tr7zw Protective License";
      url = "https://github.com/tr7zw/EntityCulling/blob/main/LICENSE-EntityCulling";
    };
    purpose = [ "client" ];
  };

  versions."26.3" = {
    common.version = "1.12.3";

    loaders = {
      fabric.prebuilt = {
        src = fetchurl {
          url = "https://cdn.modrinth.com/data/NNAgCjsB/versions/GhNW7PQ9/entityculling-fabric-1.12.3-mc26.3.jar";
          hash = "sha256-3CgkGPggQCeyten/gDs5LkXoc5yGTCkoJgcIxzHFgI8=";
        };
        name = "entityculling-fabric-1.12.3-mc26.3.jar";
      };

      neoforge.prebuilt = {
        src = fetchurl {
          url = "https://cdn.modrinth.com/data/NNAgCjsB/versions/uGQoxx7y/entityculling-neoforge-1.12.3-mc26.3.jar";
          hash = "sha256-fJuMMPmD1aE+kc/PPT8Vf8VmZosRdlYgdPTUqeUecu4=";
        };
        name = "entityculling-neoforge-1.12.3-mc26.3.jar";
      };
    };
  };
}
