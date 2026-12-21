{ fetchFromGitHub, lib }:

{
  common = {
    license = lib.licenses.mit;
    purpose = [ "client" ];
  };

  versions."26.3".loaders.fabric = {
    version = "1.2.1+mc26.3";
    src = fetchFromGitHub {
      owner = "wechirok";
      repo = "renice-shot";
      tag = "1.2.1+mc26.3";
      hash = "sha256-wYSWCX+ZRCXDTCmDCZMc02f62vXGMuss8o8eJOw7/IE=";
    };
  };
}
