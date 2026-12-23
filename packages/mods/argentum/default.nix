{ fetchFromGitHub, lib }:

{
  # Argentum is all rights reserved; it bundles Celeritas (LGPL-3.0) and SwanSong (OSL-3.0).
  common = {
    license = [
      lib.licenses.unfree
      lib.licenses.lgpl3Only
      lib.licenses.osl3
    ];
    purpose = [ "client" ];
  };

  versions."1.8.9".loaders.ploceus = {
    version = "1.3.1";
    oslVersion = "0.22.0";
    src = fetchFromGitHub {
      owner = "QuicksilverMC";
      repo = "Argentum";
      tag = "v1.3.1";
      hash = "sha256-doQXd3jSsjH8DLyHp94l5ggfG2eIEeZJQf23vrg3Fh8=";
    };
    postInstall = ''
      mkdir -p $out/share/java
      find . -path '*/build/libs/*.jar' -not -name '*-sources.jar' -not -name '*-javadoc.jar' -not -name '*-raw.jar' -not -path './buildSrc/*' -exec cp -t "$out/share/java" {} +
    '';
  };
}
