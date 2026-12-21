{ lib, mods, ... }:

{
  mods = {
    inherit (mods)
      ambientsounds
      appleskin
      better-advancements
      better-clouds
      cloth-config
      cosy-critters
      creativecore
      fabric-api
      particle-rain
      visuality
      yacl
      ;
  };

  # creativecore is only pulled in here as a dependency of client-only AmbientSounds.
  serverMods.creativecore = lib.mkDefault null;
}
