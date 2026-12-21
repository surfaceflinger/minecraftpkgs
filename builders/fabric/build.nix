{
  builderHelpers,
  gradleJdk25,
  gradle_9,
}:

args:
builderHelpers.mkModBuild (
  {
    buildJdk = gradleJdk25;
    gradle = gradle_9;
    withToolchains = true;
    withLoomCache = true;
  }
  // args
)
