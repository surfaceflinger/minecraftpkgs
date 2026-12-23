{
  files."config/cape-provider/config.json" = {
    mod = "cape-provider";
    settings = {
      activeProviderIds = [
        "minecraftcapes"
        "cosmetica"
        "optifine"
      ];
      enableElytraTexture = true;
      knownAutoActivatingProviderIdsFirstTimeMissing.mod-cape-provider = "+1000000000-12-31T23:59:59.999999999Z";
    };
  };
}
