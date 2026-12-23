{
  config,
  mods,
  modpackModules,
  ...
}:

{
  imports = [
    modpackModules.functionally-optimized
    modpackModules.matcha-flavoured
    modpackModules.delight
    modpackModules.visuals
    modpackModules.no-chat-reports
  ];

  name = "Matcha Delightful Optimized";
  version = "1.0.0";
  notes = "Functionally Optimized + Matcha Flavoured + Delightful + Visuals + No Chat Reports for Minecraft ${config.minecraftVersion}";

  mods = { inherit (mods) krypton; };
}
