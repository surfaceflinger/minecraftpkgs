# EMF's ReplayMod preprocess plugin resolves cross-project configurations during tasks, which gradle_9 (9.9.x) rejects.
{ gradle-packages, jdk25 }:

gradle-packages.mkGradle {
  version = "9.4.0";
  hash = "sha256-YOpyM1bYEmPoAC/sD8+eKw7uDAhQx6PXqwpj8szGAfM=";
  defaultJava = jdk25;
  updateScriptMajorVersion = "9";
}
