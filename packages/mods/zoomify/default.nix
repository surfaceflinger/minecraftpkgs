{ fetchFromGitHub, lib }:

{
  common = {
    license = lib.licenses.lgpl3Plus;
    purpose = [ "client" ];
  };

  versions."26.3" = {
    common = {
      version = "2.17.2+mc26.3";
      src = fetchFromGitHub {
        owner = "isXander";
        repo = "Zoomify";
        tag = "2.17.2";
        hash = "sha256-dCanUMtyoUuSJdaXBPb6xBwewWgBXq0Vamsoo+vCHFg=";
      };
    };

    shared = {
      loader = "neoforge";
      jar = "zoomify-2.17.2+mc26.3-universal.jar";
      withLoomCache = true;
      withNeoGradleCache = true;
      withStonecutter = true;
      gradleFlags = [ "--no-configuration-cache" ];
      gradleInstallFlags = [ ":26.3:build" ];
      patches = [ ./patches/common.patch ];
      postInstall = ''
        mkdir -p $out/share/java
        cp versions/26.3/build/libs/zoomify-2.17.2+mc26.3-universal.jar $out/share/java/
      '';
    };

    loaders = {
      fabric = { };
      neoforge = { };
    };
  };
}
