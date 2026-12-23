{
  runCommand,
  jdk25,
  jq,
  unzip,
  mojang,
}:
loader: minecraftVersion:

let
  inherit (loader) version offlineRepo;
  inherit (mojang.getVersion minecraftVersion) serverJar;
in
runCommand "neoforge-server-runtime-${version}"
  {
    nativeBuildInputs = [
      jdk25
      jq
      unzip
    ];
  }
  ''
    installer=${loader}/share/java/neoforge-${version}-installer.jar
    unzip -p "$installer" install_profile.json > profile.json
    jq -e --arg mc '${minecraftVersion}' '.minecraft == $mc' profile.json >/dev/null || {
      echo "NeoForge ${version} does not target Minecraft ${minecraftVersion}" >&2
      exit 1
    }

    tool=$(jq -er '.processors[] | select(.args | index("PROCESS_MINECRAFT_JAR")) | .jar' profile.json)
    toolPath=$(jq -er --arg tool "$tool" '.libraries[] | select(.name == $tool) | .downloads.artifact.path' profile.json)
    jq -er --arg tool "$tool" '.libraries[] | select(.name != $tool) | .downloads.artifact.path' profile.json |
      while IFS= read -r path; do
        case "$path" in
          */neoforge-${version}-universal.jar) src=${loader}/share/java/neoforge-${version}-universal.jar ;;
          *) src="${offlineRepo}/$path" ;;
        esac
        install -Dm644 "$src" "$out/libraries/$path"
      done

    patch=$(jq -er '.data.BINPATCH.server | ltrimstr("/")' profile.json)
    unzip -p "$installer" "$patch" > server.lzma
    java -cp "${offlineRepo}/$toolPath" net.neoforged.installertools.ConsoleTool \
      --task PROCESS_MINECRAFT_JAR --no-mod-manifest \
      --input ${serverJar} \
      --output "$out/libraries/net/neoforged/minecraft-server-patched/${version}/minecraft-server-patched-${version}.jar" \
      --extract-libraries-to "$out/libraries/" \
      --apply-patches "$PWD/server.lzma"
    unzip -p "$installer" data/unix_args.txt | sed \
      -e "s|^-DlibraryDirectory=libraries$|-DlibraryDirectory=$out/libraries|" \
      -e "s|libraries/|$out/libraries/|g" > "$out/args.txt"
  ''
