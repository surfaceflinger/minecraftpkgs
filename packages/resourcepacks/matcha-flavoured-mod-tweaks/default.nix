{ fetchurl, lib }:

{
  common = {
    license = lib.licenses.mit;
  };

  versions."26.3" = {
    version = "6.2";
    src = fetchurl {
      url = "https://raw.githubusercontent.com/bungasynek/Synek-s-Datapacks/cbe08d46249a5aa8c8517966a5d8340b784ff32b/SCMRP/SCMRP.zip";
      hash = "sha256-4hEc45XA4NFpYI6v7hF53tI3RbkmbGCBcTWo/uR4iJk=";
    };
  };
}
