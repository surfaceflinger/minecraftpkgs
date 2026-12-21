{
  fetchFromGitHub,
  lib,
  gradleJdk25,
}:

{
  common = {
    license = lib.licenses.unfree;
    purpose = [
      "client"
      "server"
    ];
  };

  versions."26.3" = {
    common.version = "0.19.8.5-26.3-refabricated";

    loaders.fabric = {
      src = fetchFromGitHub {
        owner = "Baisylia";
        repo = "Cultural-Delights-1.19.2";
        rev = "20b512c1bfce8cd3dfc06793c345593761e40166"; # 0.19.8.5-26.3-refabricated: 26.3-refabricated head
        hash = "sha256-t6e5R1ydnqknOOBh6DvMryd9cJcdQVEDG6RhFJjPK0A=";
      };
      buildJdk = gradleJdk25;
      gradleFlags = [
        "-Porg.gradle.java.installations.paths=${gradleJdk25}"
        "-Porg.gradle.java.installations.auto-detect=false"
      ];
      postPatch = ''
        sed -i 's/cc\.cassian\.asphodel:asphodel-api-fabric:1\.1\.3+''${minecraft_version}/maven.modrinth:asphodel-api:1.1.3+''${minecraft_version}-fabric/g' build.gradle
      '';
    };
  };
}
