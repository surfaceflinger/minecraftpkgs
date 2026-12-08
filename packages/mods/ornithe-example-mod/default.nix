{ fetchFromGitHub, lib }:

{
  common = {
    license = lib.licenses.cc0;
    purpose = [
      "client"
      "server"
    ];
  };

  versions."1.8.9".loaders.ornithe = {
    version = "0.0.0";
    src = fetchFromGitHub {
      owner = "OrnitheMC";
      repo = "ornithe-example-mod";
      rev = "74efedb182b3f89fa424eae4ad05bf954382d9f5"; # 0.0.0: template head
      hash = "sha256-CdGgVgxCQcQXncDtXr6sMchNG9V1bE2TzeUJg1CkBgI=";
    };
    # The template targets 1.7.2; this build pins 1.8.9.
    postPatch = ''
      sed -i 's/^[[:space:]]*minecraft_version = .*/    minecraft_version = 1.8.9/' gradle.properties
      sed -i 's/^[[:space:]]*feather_mappings = .*/    feather_mappings = 1.8.9+build.1/' gradle.properties
    '';
  };
}
