{ buildGoModule, lib }:

buildGoModule {
  pname = "mk-servers-dat";
  version = "0.1.0";
  src = ./.;
  vendorHash = null;

  meta = {
    description = "Generate Minecraft servers.dat NBT files from JSON";
    mainProgram = "mk-servers-dat";
    license = lib.licenses.mit;
  };
}
