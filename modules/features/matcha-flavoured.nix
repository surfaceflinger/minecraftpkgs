{ datapacks, resourcepacks, ... }:

{
  resourcepacks = { inherit (resourcepacks) matcha-flavoured matcha-flavoured-mod-tweaks; };

  datapacks = { inherit (datapacks) matcha-flavoured; };
}
