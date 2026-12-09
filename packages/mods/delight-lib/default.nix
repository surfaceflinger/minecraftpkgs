{ fetchFromGitHub, lib }:

{
  common = {
    license = lib.licenses.mit;
    purpose = [
      "client"
      "server"
    ];
    fabricApiVersion = "0.166.2+26.3";
  };

  versions."26.3" = {
    common = {
      version = "26.09.16-26.3-fabric";
      src = fetchFromGitHub {
        owner = "axperty";
        repo = "delightlib";
        rev = "afbda8b3c650ecb4c894e77edec98827422ba095"; # 26.09.16-26.3-fabric: 3.6.24/26.3-fabric head
        hash = "sha256-5AHJjPq69TRZ8nphgZNLGsKIybTszPWGiQx83atF4W8=";
      };
    };

    loaders.fabric = {
      postPatch = ''
        sed -i 's/^fabric_api_version *=.*/fabric_api_version=0.166.2+26.3/' gradle.properties
      '';
    };
  };
}
