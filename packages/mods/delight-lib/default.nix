{ fetchFromGitHub, lib }:

{
  common = {
    license = lib.licenses.mit;
    purpose = [
      "client"
      "server"
    ];
  };

  versions."26.3".loaders.fabric = {
    version = "26.12.22-26.2-fabric";
    buildMinecraftVersion = "26.2";
    src = fetchFromGitHub {
      owner = "axperty";
      repo = "delightlib";
      rev = "640ce7e203130be3467d5ce7378ffce924d0545b"; # 26.12.22-26.2-fabric: 26.2-fabric head
      hash = "sha256-av9sNtalLsermJ6pSsi+5L74S50iXxQxFJ3Y8MnNXaw=";
    };
  };
}
