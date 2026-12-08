{ fetchFromGitHub, lib }:

{
  common = {
    license = lib.licenses.cc-by-nc-sa-40;
  };

  versions."26.3" = {
    version = "1.12.10";
    src = fetchFromGitHub {
      owner = "kleiwright";
      repo = "matcha-flavoured";
      rev = "727771947e7d245b6e3003df19e8080d4be7e00a"; # 1.12.10: untagged pack source
      hash = "sha256-V9iTLkIBaFyA/yyj+OHos5K7rwYItuUc/wAqZUpCcMI=";
    };
    subdir = "MF_resourcepack";
  };
}
