{
  files."config/lambdynlights.toml" = {
    mod = "lambdynamiclights";
    settings = {
      mode = "fastest";
      light_sources = {
        water_sensitive_check = false;
        entities = false;
        self = true;
        tnt = "simple";
        creeper = "simple";
      };
    };
  };
}
