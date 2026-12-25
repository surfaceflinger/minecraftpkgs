{ fetchFromGitHub, lib }:

{
  common = {
    license = lib.licenses.mit;
    purpose = [ "client" ];
  };

  versions."26.3".loaders.fabric = {
    version = "1.2.2+mc26.3";
    src = fetchFromGitHub {
      owner = "wechirok";
      repo = "renice-shot";
      tag = "1.2.2+mc26.3";
      hash = "sha256-5kNH/3+LIrUEaWNpC9S1toKSuR0ADmLJhLNhM2FVKDo=";
    };
  };
}
