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
    version = "26.12.22-26.3-fabric";
    src = fetchFromGitHub {
      owner = "axperty";
      repo = "moredelight";
      rev = "a72a02b82db18e0e94df88677d415cea910a9784"; # 26.12.22-26.3-fabric: 26.3-fabric head
      hash = "sha256-N5B5NU6KgtZ2cdoJrT1UNMBVNWGUM8c4QlEeaL0L2NU=";
    };
    postPatch = ''
      sed -i 's/^fabric_api_version *=.*/fabric_api_version=0.166.2+26.3/' gradle.properties
    '';
  };
}
