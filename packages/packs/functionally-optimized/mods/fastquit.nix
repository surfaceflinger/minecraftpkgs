{
  config,
  lib,
  mods,
  ...
}:

{
  mods = { inherit (mods) fastquit; };

  files."config/fastquit.toml" = {
    enable = lib.mkDefault (config.mods.fastquit != null);
    settings = {
      renderSavingScreen = false;
      showToasts = false;
      showSavingTime = "FALSE";
      allowMultipleServers = false;
    };
  };
}
