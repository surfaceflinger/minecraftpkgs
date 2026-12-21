{ fetchFromGitHub, lib }:

{
  common = {
    license = lib.licenses.lgpl3Plus;
    purpose = [ "client" ];
  };

  versions."26.3".loaders.fabric = {
    version = "2.3.0-beta.11+26.3";
    src = fetchFromGitHub {
      owner = "opekope2";
      repo = "OptiGUI";
      tag = "2.3.0-beta.11+26.3";
      hash = "sha256-aY/1HbXSYE198uV/7aHveChkg49LSFIg6ohkERv1JwE=";
    };
    gradleInstallFlags = [ ":OptiGUI:assemble" ];
    jarDir = "OptiGUI/build/libs";
  };
}
