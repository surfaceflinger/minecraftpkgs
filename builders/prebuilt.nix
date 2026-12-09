{ stdenv }:

{
  pname,
  version,
  license,
  purpose,
  prebuilt,
}:

stdenv.mkDerivation {
  inherit pname version;
  dontUnpack = true;

  installPhase = ''
    mkdir -p $out/share/java
    cp ${prebuilt.src} "$out/share/java/${prebuilt.name}"
  '';

  meta = { inherit license purpose; };
}
