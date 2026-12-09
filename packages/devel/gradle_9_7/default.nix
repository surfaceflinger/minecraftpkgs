# Stonecutter 0.10 projects trip nixpkgs gradle_9 (9.9.x) on root-project flags.
{ gradle-packages, jdk25 }:

gradle-packages.mkGradle {
  version = "9.7.0";
  hash = "sha256-hPu6Rcf0xkq8d0YOHAD1Qen5YOPH7SU48e3hnqzYc64=";
  defaultJava = jdk25;
  updateScriptMajorVersion = "9";
}
