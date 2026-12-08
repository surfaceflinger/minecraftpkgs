{ fetchFromGitHub }:

{
  versions."1.8.9".loaders.ploceus = {
    version = "1.1.1";
    oslVersion = "0.22.0";
    src = fetchFromGitHub {
      owner = "QuicksilverMC";
      repo = "Argentum";
      rev = "5c5fa56e589ca7f62885baa2ed518a8e8b8a0299";
      hash = "sha256-JCQYF0e71cfpYM+H8uzux4AT8ZZSQSfSfeOAWaVZ1t8=";
    };
    postInstall = ''
      mkdir -p $out/share/java
      find . -path '*/build/libs/*.jar' -not -name '*-sources.jar' -not -path './buildSrc/*' -exec cp {} $out/share/java/ \;
    '';
  };
}
