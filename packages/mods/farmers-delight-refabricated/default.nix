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
      version = "26.3-3.6.32";
      src = fetchFromGitHub {
        owner = "MehVahdJukaar";
        repo = "FarmersDelightRefabricated";
        rev = "e844466aebcff47f8bee8af2d61ee689e0ecbab4"; # 26.3-3.6.32: fabric/latest/26.3 head
        hash = "sha256-028CNVUxQwDcLordELWW3AaqYPaED71nWbZ9vOF/xtc=";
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
