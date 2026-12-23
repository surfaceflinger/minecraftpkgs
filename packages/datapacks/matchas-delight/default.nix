{ fetchFromGitHub, lib }:

{
  common = {
    license = lib.licenses.cc-by-nc-sa-40;
  };

  versions."26.3" = {
    version = "1.8.2+HOTFIX";
    src = fetchFromGitHub {
      owner = "bungasynek";
      repo = "Synek-s-Datapacks";
      rev = "c67b504468cb1714493a9cdfa601ef34dfefaccb"; # 1.8.2+HOTFIX: main
      hash = "sha256-WV+ngkRtGqSPrw15HaV7g3SdaIG+/ZO+foeqR/NuBpE=";
    };
    subdir = "MatchaDelight";
  };
}
