{
  fetchFromGitHub,
  lib,
  gradle_9_7,
}:

{
  common = {
    license = lib.licenses.lgpl3Only;
    purpose = [ "client" ];
    fabricApiVersion = "0.166.2+26.3";
  };

  versions."26.3".loaders.fabric = {
    version = "3.0.1+26.3";
    src = fetchFromGitHub {
      owner = "PepperCode1";
      repo = "Continuity";
      rev = "fe34da420aa188c92a5d3e325b12742d56c88474"; # 3.0.1+26.3: 26.3/dev head
      hash = "sha256-v7n/j6fEZUEGnc4slr888SFzZyS80TjMJd3sHb/Dhi0=";
    };
    gradle = gradle_9_7;
    postPatch = ''
      sed -i 's/^fabric_version = .*/fabric_version = 0.166.2+26.3/' gradle.properties
    '';
  };
}
