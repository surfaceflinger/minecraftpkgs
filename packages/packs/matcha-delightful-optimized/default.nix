{ config, mods, ... }:

{
  imports = [
    ../functionally-optimized
    ../../../modules/features/matcha-flavoured.nix
    ../../../modules/features/delight.nix
    ../../../modules/features/visuals.nix
    ../../../modules/features/no-chat-reports.nix
  ];

  name = "Matcha Delightful Optimized";
  version = "1.0.0";
  notes = "Functionally Optimized + Matcha Flavoured + Delightful + Visuals + No Chat Reports for Minecraft ${config.minecraftVersion}";

  mods = { inherit (mods) krypton; };
}
