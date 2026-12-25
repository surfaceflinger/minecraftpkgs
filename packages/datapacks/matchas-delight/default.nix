{ fetchFromGitHub, lib }:

{
  common = {
    license = lib.licenses.cc-by-nc-sa-40;
  };

  versions."26.3" = {
    version = "1.8.3";
    src = fetchFromGitHub {
      owner = "bungasynek";
      repo = "Synek-s-Datapacks";
      rev = "3e86425f9da48a1bf6842d6e0697abbf57b94780"; # 1.8.3: main
      hash = "sha256-whrW0M7ym0Jug0lyg29eVVcGDKLXVhDL8q6kC4Rh5cE=";
    };
    subdir = "MatchaDelight";
  };
}
