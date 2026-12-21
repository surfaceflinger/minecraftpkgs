{
  config,
  lib,
  mods,
  ...
}:

{
  mods = { inherit (mods) sodium-shadowy-path-blocks; };

  files."config/sodium-shadowy-path-blocks-options.json" = {
    enable = lib.mkDefault (config.mods.sodium-shadowy-path-blocks != null);
    settings = {
      shadowyness_percent = 85;
      only_affect_path_blocks = true;
      vanilla_path_block_lighting = true;
    };
  };
}
