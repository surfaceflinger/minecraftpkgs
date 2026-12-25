if .minecraft != $mc then error("NeoForge \($ver) targets Minecraft \(.minecraft), requested \($mc)") else . end |
{
  formatVersion: 1,
  name: "NeoForge",
  uid: $uid,
  version: $ver,
  order: 5,
  type: "release",
  mainClass: "io.github.zekerzhayard.forgewrapper.installer.Main",
  "+jvmArgs": [
    "-Dforgewrapper.librariesDir=../libraries",
    "-Dforgewrapper.minecraft=${library_directory}/com/mojang/minecraft/\($mc)/minecraft-\($mc)-client.jar"
  ],
  minecraftArguments: ([
    "--username ${auth_player_name} --version ${version_name} --gameDir ${game_directory}",
    "--assetsDir ${assets_root} --assetIndex ${assets_index_name} --uuid ${auth_uuid}",
    "--accessToken ${auth_access_token} --userType ${user_type} --versionType ${version_type}",
    $version.arguments.game[]
  ] | join(" ")),
  requires: [{ uid: "net.minecraft", equals: $mc }],
  conflicts: $conflicts,
  libraries: ([$wrapper] + $version.libraries)
}
