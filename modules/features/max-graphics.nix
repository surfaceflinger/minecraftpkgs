{ lib, ... }:

let
  override = lib.mkOverride 90;
in
{
  files = {
    "config/bettergrass.json".settings = {
      general = {
        betterGrassMode = override "FANCY";
        resourcePackCompatibilityMode = true;
      };
      betterSnow.betterSnowMode = "LAMBDA";
    };

    "config/iris.properties".settings = {
      maxShadowRenderDistance = override 32;
    };

    "config/lambdynlights.toml".settings = {
      mode = override "fancy";
      light_sources = {
        water_sensitive_check = override true;
        entities = override true;
      };
    };

    "options.txt".settings = {
      ao = true;
      biomeBlendRadius = override 7;
      cloudRange = override 128;
      cutoutLeaves = override true;
      entityDistanceScaling = override 5.0;
      entityShadows = override true;
      graphicsPreset = override "\"custom\"";
      improvedTransparency = true;
      maxAnisotropyBit = 3;
      mipmapLevels = override 4;
      particles = override 0;
      renderClouds = override "\"true\"";
      renderDistance = override 32;
      textureFiltering = override 2;
      vignette = true;
      weatherRadius = override 10;
    };
  };
}
