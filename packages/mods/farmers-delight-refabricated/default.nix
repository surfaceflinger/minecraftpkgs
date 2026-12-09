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
        rev = "fe0042f49031049d69eb0477a18a9ee57cae48d2"; # 26.3-3.6.31: fabric/latest/26.3 head
        hash = "sha256-/c92kSW6N5csop43UHwiUKd+PRHi4g35tEEKbLtbtiE=";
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
