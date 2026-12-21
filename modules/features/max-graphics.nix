{ lib, ... }:

{
  files = {
    "config/bettergrass.json".settings = {
      general = {
        betterGrassMode = lib.mkForce "FANCY";
        resourcePackCompatibilityMode = true;
      };
      betterSnow.betterSnowMode = "LAMBDA";
    };

    "config/iris.properties".settings = {
      maxShadowRenderDistance = lib.mkForce 32;
    };

    "config/lambdynlights.toml".settings = {
      mode = lib.mkForce "fancy";
      light_sources = {
        water_sensitive_check = lib.mkForce true;
        block_entities = lib.mkForce true;
        entities = lib.mkForce true;
      };
    };

    "options.txt".settings = {
      ao = true;
      biomeBlendRadius = lib.mkForce 7;
      cloudRange = lib.mkForce 128;
      cutoutLeaves = lib.mkForce true;
      entityDistanceScaling = lib.mkForce 5.0;
      entityShadows = lib.mkForce true;
      graphicsPreset = lib.mkForce "\"fancy\"";
      improvedTransparency = true;
      maxAnisotropyBit = 4;
      mipmapLevels = lib.mkForce 4;
      particles = lib.mkForce 0;
      renderClouds = lib.mkForce "\"true\"";
      renderDistance = lib.mkForce 32;
      textureFiltering = lib.mkForce 2;
      vignette = true;
      weatherRadius = lib.mkForce 10;
    };
  };
}
