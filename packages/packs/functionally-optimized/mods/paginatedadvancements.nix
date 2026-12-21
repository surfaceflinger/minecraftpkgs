{
  config,
  lib,
  mods,
  ...
}:

{
  mods = { inherit (mods) paginatedadvancements; };

  files."config/PaginatedAdvancements.json5" = {
    enable = lib.mkDefault (config.mods.paginatedadvancements != null);
    settings = {
      PinningEnabled = false;
      ShowAdvancementIDInDebugTooltip = false;
      ShowDebugInfo = "ALWAYS";
      MaxCriterionEntries = 6;
      FadeOutBackgroundOnAdvancementHover = false;
      SaveLastSelectedTab = false;
      PinnedTabs = [ ];
      LastSelectedTab = "";
      SpacingBetweenHorizontalTabs = 4;
      SpacingBetweenPinnedTabs = 2;
    };
  };
}
