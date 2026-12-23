{ fetchFromGitHub, lib }:

{
  common = {
    license = lib.licenses.wtfpl;
    purpose = [ "client" ];
  };

  versions."26.3" = {
    common = {
      version = "MC26.3-v1.4.0";
      src = fetchFromGitHub {
        owner = "Aizistral-Studios";
        repo = "No-Chat-Restrictions";
        rev = "6e82f697367f65c3e46b7214539960784a176c45"; # MC26.3-v1.4.0: 26.3.X head
        hash = "sha256-dSgAw2zXPb1uOe8NdWqNQccpdQwWahWRFNdTjvLscas=";
      };
    };

    loaders = {
      fabric = {
        postPatch = ''
          cp -r Fabric/. .
          sed -i 's|rootProject.file("../CHANGELOG.md")|rootProject.file("CHANGELOG.md")|g' build.gradle
          sed -i 's/^fabric_api_version=.*/fabric_api_version=0.166.2+26.3/' gradle.properties
        '';
      };

      neoforge = {
        withNeoGradleCache = true;
        # Reproducibility: NeoGradle rewrites the jar with current timestamps.
        normalizeJars = true;
        postPatch = ''
          cp -r NeoForge/. .
          sed -i 's|rootProject.file("../CHANGELOG.md")|rootProject.file("CHANGELOG.md")|g' build.gradle
        '';
      };
    };
  };
}
