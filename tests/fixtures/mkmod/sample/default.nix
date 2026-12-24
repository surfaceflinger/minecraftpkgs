_:

{
  common = {
    version = "from-global";
    license = "global-license";
    purpose = [ "client" ];
    gradleFlags = [ "-Pglobal" ];
  };

  versions."26.3" = {
    common = {
      version = "from-mc";
      gradleFlags = [ "-Pmc" ];
    };

    loaders = {
      fabric = {
        gradleFlags = [ "-Ploader" ];
      };
      neoforge = { };
    };
  };
}
