{
  fetchFromGitHub,
  fetchurl,
  lib,
  gradleJdk25,
}:

{
  common = {
    license = lib.licenses.mit;
    purpose = [ "client" ];
  };

  versions."26.3" = {
    common.version = "2.9.0+26.3";

    loaders = {
      fabric = {
        src = fetchFromGitHub {
          owner = "DaFuqs";
          repo = "PaginatedAdvancements";
          rev = "f5eb9075936c7e3daee57c6cb10597d2a6745178"; # 2.9.0+26.3: 26.3-fabric head, no tag
          hash = "sha256-j5hA3FCnOx1DLfgefHhKa9qoc2oidIjusHQoriba9Fk=";
        };
        buildJdk = gradleJdk25;
        gradleFlags = [
          "-Porg.gradle.java.installations.paths=${gradleJdk25}"
          "-Porg.gradle.java.installations.auto-detect=false"
        ];
      };

      # Upstream 26.3-neoforge branch stopped at an incomplete 26.2 commit; final 2.9.0+26.3 NeoForge source was not pushed.
      neoforge.prebuilt = {
        src = fetchurl {
          url = "https://cdn.modrinth.com/data/pJogNFap/versions/AwBbwBb2/PaginatedAdvancements-2.9.0%2B26.3-neoforge.jar";
          hash = "sha256-aroxh8PxW23clq0czRXY9TKw5EgY+IDU57cfTRF/dWA=";
        };
        name = "PaginatedAdvancements-2.9.0+26.3-neoforge.jar";
      };
    };
  };
}
