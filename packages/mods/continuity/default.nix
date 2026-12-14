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
      rev = "fa4bea47e6146354de2adc3b8d0950852f22746b"; # 3.0.1+26.3: 26.3/dev head
      hash = "sha256-j1se4D3Nfr1XghbC0h/wYTGTcCeWr0v9DLl7oUPbdaE=";
    };
    gradle = gradle_9_7;
    postPatch = ''
      sed -i 's/^fabric_version = .*/fabric_version = 0.166.2+26.3/' gradle.properties
    '';
  };
}
