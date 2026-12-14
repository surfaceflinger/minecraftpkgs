{ fetchFromGitHub, lib }:

{
  common = {
    license = lib.licenses.mit;
    purpose = [
      "client"
      "server"
    ];
    fabricApiVersion = "0.166.2+26.3";
  };

  versions."26.3" = {
    common = {
      version = "26.3-3.6.31";
      src = fetchFromGitHub {
        owner = "MehVahdJukaar";
        repo = "FarmersDelightRefabricated";
        rev = "a320413fbcc9c4749534821922d6ac05ac9ca15f"; # 26.3-3.6.31: fabric/latest/26.3 head
        hash = "sha256-n5/e5IpI9qhnZcF3NPVPVG9tLFyDpHfdVHDbV6WibG8=";
      };
    };

    loaders.fabric = {
      postPatch = ''
        sed -i 's/^fabric_api_version *=.*/fabric_api_version=0.166.2+26.3/' gradle.properties
        # Ladysnake's YACL mirror returns 502; use Isxander's maven instead.
        sed -i "s|https://maven.ladysnake.org/releases|https://maven.isxander.dev/releases|" build.gradle
      '';
    };
  };
}
