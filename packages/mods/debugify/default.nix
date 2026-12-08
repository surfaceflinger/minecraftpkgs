{ fetchFromGitHub, lib }:

{
  common = {
    license = lib.licenses.lgpl3Only;
    purpose = [
      "client"
      "server"
    ];
  };

  versions."26.3".loaders.fabric = {
    version = "26.3.0.0";
    src = fetchFromGitHub {
      owner = "isXander";
      repo = "Debugify";
      rev = "11a0aa9b1d9f7a29964417a36488fc644bc2cd05"; # 26.3.0.0: untagged source plus localization merge
      hash = "sha256-MygluvlOQJI4ViT+X6WAGNNEnAFhd3nI9wpQb2nO+Qw=";
    };
  };
}
