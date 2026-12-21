{
  jdk25,
  lib,
  loaderPackages,
  mojang,
  stdenv,
}:

let
  mc = mojang.getVersion "26.3";
in
stdenv.mkDerivation {
  pname = "global-datapacks";
  version = "1.0.0";
  src = ./.;

  nativeBuildInputs = [ jdk25 ];

  buildPhase = ''
    mkdir -p classes/META-INF
    javac --release 25 \
      -cp "${mc.clientJar}:${loaderPackages.fabric-loader.runtimeLibs}/*" \
      -d classes \
      PackRepositoryMixin.java
    cp fabric.mod.json global_datapacks.mixins.json classes/
    cp neoforge.mods.toml classes/META-INF/neoforge.mods.toml
    find classes -exec touch -d '@315532800' {} +
    mkdir -p $out/share/java
    jar --create --date=1980-01-01T00:00:02Z \
      --file "$out/share/java/global-datapacks-1.0.0.jar" \
      -C classes .
  '';

  dontInstall = true;

  meta = {
    description = "Minimal Fabric/NeoForge mod loading datapacks from <gameDir>/datapacks/";
    license = lib.licenses.mit;
    purpose = [
      "client"
      "server"
    ];
  };
}
