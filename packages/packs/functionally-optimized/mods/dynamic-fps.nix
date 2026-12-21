{
  config,
  lib,
  mods,
  ...
}:

{
  mods = { inherit (mods) dynamic-fps; };

  files."config/dynamic_fps.json" = {
    enable = lib.mkDefault (config.mods.dynamic-fps != null);
    settings = {
      idle.condition = "none";
      battery_tracker.notifications = false;
      download_natives = false;
      states = {
        unfocused = {
          frame_rate_target = 30;
          run_garbage_collector = true;
        };
        invisible.run_garbage_collector = true;
        unplugged.frame_rate_target = -1;
      };
    };
  };
}
