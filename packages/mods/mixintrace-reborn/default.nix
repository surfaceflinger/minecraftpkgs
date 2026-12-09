{ fetchFromGitHub, lib }:

{
  common = {
    license = lib.licenses.mit;
    purpose = [
      "client"
      "server"
    ];
  };

  versions."26.3" = {
    common = {
      version = "1.0";
      src = fetchFromGitHub {
        owner = "IAFEnvoy";
        repo = "MixinTrace-Reborn";
        rev = "2d1af169d1d42a99a21add5e1e825d934579068b"; # 1.0: main head
        hash = "sha256-oRKob7vwh02vd9iYdsOpIhps+VCvIjVs3DXmFkw5ods=";
      };
      gradleFlags = [ "--no-configuration-cache" ];
      gradleInstallFlags = [ ":26.1-unobfuscate:assemble" ];
      postPatch = ''
        sed -i '/match("1\.20/d; /match("1\.21/d' settings.gradle.kts
        sed -i 's/id("net.neoforged.moddev") version "2\.0\.141"/id("net.neoforged.moddev") version "2.0.147"/' stonecutter.gradle.kts
        sed -i 's/^deps\.minecraft=26\.1$/deps.minecraft=26.3/; s/^deps\.neoforge=.*/deps.neoforge=26.3.0.119/; s/^deps\.fabric-loader=.*/deps.fabric-loader=0.20.1/; s/^deps\.fabric-api=.*/deps.fabric-api=0.169.0+26.3/' versions/26.1-unobfuscate/gradle.properties
        sed -i 's|version = property("deps.neoforge") as String|enable { version = property("deps.neoforge") as String; isDisableRecompilation = true }|' build.unobfuscate.gradle.kts
      '';
      postInstall = ''
        mkdir -p $out/share/java
        find versions/26.1-unobfuscate/build/libs -maxdepth 1 -name '*.jar' -not -name '*-sources.jar' -not -name '*-javadoc.jar' -not -name '*-raw.jar' -exec cp {} $out/share/java/ \;
      '';
    };

    loaders = {
      fabric = {
        withNeoFormCache = true;
        lockFile = ./locks/neoforge-26_3.lock; # same universal build for both loaders
      };

      neoforge = { };
    };
  };
}
