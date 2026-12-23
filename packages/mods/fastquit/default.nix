{ fetchFromGitHub, lib }:

{
  common = {
    license = lib.licenses.mit;
    purpose = [ "client" ];
  };

  versions."26.3".loaders.fabric = {
    version = "3.1.5+mc26.2";
    buildMinecraftVersion = "26.2";
    # Reproducibility: post-processing writes current timestamps into the jar.
    normalizeJars = true;
    src = fetchFromGitHub {
      owner = "contariaa";
      repo = "FastQuit";
      rev = "8efed17360a89ca0b23d56a88830a2b3d535eeed"; # 3.1.5+mc26.2: no tag
      hash = "sha256-Q7AfLatLyiN4dq7+/6qoTTc6fCCNnDYZ9OUp7S9a3r0=";
    };
  };
}
