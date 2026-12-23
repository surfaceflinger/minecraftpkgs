{
  config,
  lib,
  modpackModules,
  ...
}:

{
  imports = [
    modpackModules.matcha-flavoured
    modpackModules.delight
  ];

  name = lib.mkDefault "Matcha Delightful";
  version = lib.mkDefault "1.0.0";
  notes = lib.mkDefault "Matcha Flavoured + Farmer's Delight, Ecologics, Naturalist, Streams, and Continents for Minecraft ${config.minecraftVersion}";
  minecraftVersion = lib.mkDefault "26.3";
  loader = lib.mkDefault "fabric";
}
