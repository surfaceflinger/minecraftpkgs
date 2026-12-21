{
  fetchFromGitHub,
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

      neoforge = {
        withNeoGradleCache = true;
        src = fetchFromGitHub {
          owner = "DaFuqs";
          repo = "PaginatedAdvancements";
          rev = "316daf55cfe49511a58a96db393e0dbb476bff1f"; # 2.9.0+26.3: 26.3-neoforge head, patched to match 2.9.0+26.3
          hash = "sha256-PFq+hYBf8FVDFgOeU7tkuYwimCOs4MmvCvGv2z0htno=";
        };
        patches = [ ./patches/neoforge-26_3.patch ];
      };
    };
  };
}
