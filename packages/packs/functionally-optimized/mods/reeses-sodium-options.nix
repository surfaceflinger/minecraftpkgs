{
  files."config/reeses_sodium_options.json" = {
    mod = "reeses-sodium-options";
    settings = {
      tabHeaderVersionLabels = false;
      collapsibleGroups = false;
      # Without this key, tab filtering follows hideNonMatchingOptions.
      hideNonMatchingTabs = true;
      resetButtonOverlay = false;
    };
  };
}
