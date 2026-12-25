{
  formatVersion: 1,
  name: "Fabric Loader",
  uid: $uid,
  version: $ver,
  order: 10,
  type: "release",
  mainClass: .mainClass.client,
  requires: [{ uid: "net.fabricmc.intermediary" }],
  conflicts: $conflicts,
  libraries: ((.libraries.common + .libraries.client | map({ name, url })) + [{
    "MMC-hint": "local",
    "MMC-filename": $file,
    name: "net.fabricmc:fabric-loader:\($ver)"
  }])
}
