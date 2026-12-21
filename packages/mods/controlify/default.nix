{ fetchFromGitHub, lib }:

{
  common = {
    license = lib.licenses.lgpl3Plus;
    purpose = [
      "client"
      "server"
    ];
  };

  versions."26.3" = {
    common = {
      version = "4.1.0";
      src = fetchFromGitHub {
        owner = "isXander";
        repo = "Controlify";
        tag = "4.1.0";
        hash = "sha256-gR+OV8Lz5WkNp6Td4z+4cvRn0L1rnFxFlnmCvdhTKxc=";
      };
    };

    shared = {
      loader = "neoforge";
      withLoomCache = true;
      withNeoGradleCache = true;
      withStonecutter = true;
      gradleFlags = [ "--no-configuration-cache" ];
      gradleInstallFlags = [ ":26.3:build" ];
      patches = [ ./patches/common.patch ];
      postInstall = ''
        mkdir -p $out/share/java
        find versions/26.3/build/libs -maxdepth 1 \( -name '*-fabric.jar' -o -name '*-neoforge.jar' \) -exec cp {} $out/share/java/ \;
      '';
    };

    loaders = {
      fabric.jar = "controlify-4.1.0+mc26.3-fabric.jar";
      neoforge.jar = "controlify-4.1.0+mc26.3-neoforge.jar";
    };
  };
}
