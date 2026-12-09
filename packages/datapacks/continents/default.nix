{ fetchurl }:

{
  common = {
    license = {
      fullName = "Stardust Labs License";
      shortName = "Stardust-Labs";
      url = "https://github.com/Stardust-Labs-MC/Continents/blob/1.21/license.txt";
      free = false;
    };
  };

  versions."26.3" = {
    version = "1.2.1";
    src = fetchurl {
      url = "https://cdn.modrinth.com/data/bQ5TJA1E/versions/MgPnNUZq/Continents_v1.2.1%2B26.3.zip";
      hash = "sha256-mCF6ZzgPAu+NmchL7w3bDH6AlOM/nG/wEdKJdRpyYfE=";
    };
  };
}
