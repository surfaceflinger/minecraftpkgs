{ fetchFromGitHub }:

{
  versions."26.3".loaders.fabric = {
    version = "0.3.0-alpha.0.7+26.3";
    src = fetchFromGitHub {
      owner = "RelativityMC";
      repo = "ScalableLux";
      rev = "066a8cbeee56c5a164e5406c7518b9486e466cfa";
      hash = "sha256-Xyo+G7CrFNj2/7FJpVU+FIfICSYrtjBvKTSiwbSXG1I=";
      fetchSubmodules = true;
    };
    postPatch = ''
      sed -i 's/version = project.mod_version + "." + getVersionSuffix()/version = project.mod_version + ".7"/' build.gradle
    '';
    postInstall = ''
      mkdir -p $out/share/java
      cp build/libs/*-all.jar $out/share/java/
    '';
  };
}
