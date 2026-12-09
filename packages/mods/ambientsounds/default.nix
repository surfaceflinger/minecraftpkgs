{ fetchurl, lib }:

{
  common = {
    license = lib.licenses.lgpl3Only;
    purpose = [ "client" ];
  };

  versions."26.3" = {
    common.version = "6.3.11";

    loaders = {
      fabric.prebuilt = {
        src = fetchurl {
          url = "https://cdn.modrinth.com/data/fM515JnW/versions/LFUkYKC1/AmbientSounds_FABRIC_v6.3.11_mc26.3.jar";
          hash = "sha256-XpZ3sG7SragQi0Lh14NVhTtRk1ZdYa88lQmYE0T6GnM=";
        };
        name = "AmbientSounds_FABRIC_v6.3.11_mc26.3.jar";
      };

      neoforge.prebuilt = {
        src = fetchurl {
          url = "https://cdn.modrinth.com/data/fM515JnW/versions/dCMudV9Z/AmbientSounds_NEOFORGE_v6.3.11_mc26.3.jar";
          hash = "sha256-pJxnZ3qllk6lr7+3YTu8jgF0M5lWD3ttQFzSeU1D1I0=";
        };
        name = "AmbientSounds_NEOFORGE_v6.3.11_mc26.3.jar";
      };
    };
  };
}
