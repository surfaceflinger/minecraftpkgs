{
  config,
  lib,
  mods,
  ...
}:

{
  mods = {
    inherit (mods) no-chat-reports no-chat-restrictions;
    fabric-api = lib.mkIf (config.loader == "fabric") mods.fabric-api;
  };
}
