{
  fetchFromGitHub,
  lib,
  gradleJdk25,
}:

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
    buildJdk = gradleJdk25;
    gradleFlags = [
      "-Porg.gradle.java.installations.paths=${gradleJdk25}"
      "-Porg.gradle.java.installations.auto-detect=false"
    ];
    gradleInstallFlags = [ ":OptiGUI:assemble" ];
    postInstall = ''
      mkdir -p $out/share/java
      find OptiGUI/build/libs -maxdepth 1 -name '*.jar' -not -name '*-sources.jar' -not -name '*-javadoc.jar' -not -name '*-raw.jar' -exec cp {} $out/share/java/ \;
    '';
  };
}
