{
  fetchFromGitHub,
  lib,
  gradle_9_7,
}:

{
  common = {
    license = lib.licenses.asl20;
    purpose = [ "client" ];
    fabricApiVersion = "0.166.2+26.3";
  };

  versions."26.3".loaders.fabric = {
    version = "1.8.8+fabric.26.3";
    src = fetchFromGitHub {
      owner = "UltimatChamp";
      repo = "BetterGrassify";
      tag = "1.8.8+fabric.26.3";
      hash = "sha256-zWo5IwJwkZhbkOJNsoM1rj2MnJ7bS9lXbU0Uxz6wCXI=";
    };
    gradle = gradle_9_7;
    gradleInstallFlags = [ ":26.3:build" ];
    postConfigureExtra = ''
      if [ -f stonecutter.gradle.kts ]; then
        for f in "$GRADLE_USER_HOME"/init.d/*-init.gradle; do
          sed -i 's/gradle.projectsLoaded {/gradle.projectsEvaluated {/' "$f"
        done
      fi
    '';
    postPatch = ''
      sed -i 's/^deps\.fapi_version=.*/deps.fapi_version=0.166.2+26.3/' versions/26.3/gradle.properties
      sed -i '/id("dev\.kikugie\.fletching-table")/d; /^fletchingTable {/,/^}/d' buildSrc/src/main/kotlin/project-base.gradle.kts
      sed -i '/dev\.kikugie:fletching-table/d' buildSrc/build.gradle.kts
      sed -i \
        -e 's|api(fletchingTable\.modrinth("modmenu", stonecutter\.current\.project + " + 26\.3-rc-1", "fabric"))|api("maven.modrinth:modmenu:21.0.2")|' \
        -e 's|implementation(fletchingTable\.modrinth("sodium", stonecutter\.current\.project, "fabric"))|implementation("maven.modrinth:sodium:mc26.3-0.9.4-fabric")|' \
        -e 's|compileOnly(fletchingTable\.modrinth("wilder-wild", stonecutter\.current\.project + " + 26\.2", "fabric"))|compileOnly("maven.modrinth:wilder-wild:4.3.3-mc26.3-fabric")|' \
        -e 's|compileOnly(fletchingTable\.modrinth("frozenlib", stonecutter\.current\.project + " + 26\.2", "fabric"))|compileOnly("maven.modrinth:frozenlib:3.0.3-mc26.3-fabric")|' \
        build_noremap.gradle.kts
    '';
    postInstall = ''
      mkdir -p $out/share/java
      find versions/26.3/build/libs -maxdepth 1 -name '*.jar' -not -name '*-sources.jar' -not -name '*-javadoc.jar' -not -name '*-raw.jar' -exec cp {} $out/share/java/ \;
    '';
  };
}
