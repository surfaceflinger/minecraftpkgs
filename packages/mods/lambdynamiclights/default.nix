{ fetchFromGitHub }:

{
  common = {
    license = {
      fullName = "The Lambda License";
      shortName = "Lambda-License";
      url = "https://github.com/LambdAurora/LambDynamicLights/blob/v4.13.1+26.3/LICENSE";
      free = false;
    };
    purpose = [ "client" ];
  };

  versions."26.3" = {
    common = {
      version = "4.13.1+26.3";
      src = fetchFromGitHub {
        owner = "LambdAurora";
        repo = "LambDynamicLights";
        tag = "v4.13.1+26.3";
        hash = "sha256-Vaz1OhSBGcJH/4flAk/rWiZMdPYazcyESRtqRSrRexw=";
      };
    };

    shared = {
      loader = "fabric";
      jar = "lambdynamiclights-4.13.1+26.3.jar";
      fabricApiVersion = "0.166.2+26.3";
      gradleInstallFlags = [ "shadowJar" ];
      postPatch = ''
        sed -i 's/^fabric-api = ".*"/fabric-api = "0.166.2+26.3"/' gradle/libs.versions.toml
        sed -i '/version = (version as String) + "-local"/d' build_logic/src/main/kotlin/lambdynamiclights-common.gradle.kts
      '';
    };

    loaders = {
      fabric = { };
      neoforge = { };
    };
  };
}
