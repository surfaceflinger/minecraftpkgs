{
  fabricAndNeoForge,
  fetchFromGitHub,
  lib,
}:

{
  common = {
    license = lib.licenses.lgpl3Plus;
    purpose = [ "client" ];
  };

  versions."26.3" = {
    common = {
      version = "1.5.1+mc26.3";
      src = fetchFromGitHub {
        owner = "ceeden";
        repo = "betterblockentities";
        tag = "mc26.3-1.5.1";
        hash = "sha256-JUlungy98kJA+gnOoubBZQjyFpKN1p0BA2eo+hIUzKA=";
      };
      gradleFlags = [ "-Pbuild.release" ];
      jarDir = "build/mod";
    };

    loaders = fabricAndNeoForge (
      loader: other: {
        withLoomCache = true;
        gradleInstallFlags = [ ":${loader}:build" ];
        postPatch = ''
          sed -i '/include("${other}")/d' settings.gradle.kts
          sed -i 's/0.160.5+26.3/0.166.2+26.3/' buildSrc/src/main/kotlin/BuildConfig.kt
        '';
      }
    );
  };
}
