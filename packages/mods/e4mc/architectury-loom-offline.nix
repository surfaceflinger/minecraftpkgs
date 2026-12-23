{
  gradleJdk25,
  gradle_9,
  runCommand,
}:

let
  version = "1.13.469";
in
{
  "dev.architectury:architectury-loom:${version}"."architectury-loom-${version}.jar" =
    src:
    runCommand "architectury-loom-${version}-offline.jar" { nativeBuildInputs = [ gradleJdk25 ]; } ''
      mkdir -p src/dev/architectury/loom/mcpconfig/steplogic classes
      cat > src/dev/architectury/loom/mcpconfig/steplogic/DownloadManifestFileLogic.java <<'EOF'
      package dev.architectury.loom.mcpconfig.steplogic;

      import java.io.IOException;
      import java.nio.file.Files;
      import java.nio.file.Path;
      import java.nio.file.StandardCopyOption;
      import net.fabricmc.loom.configuration.providers.minecraft.MinecraftVersionMeta;
      import net.fabricmc.loom.util.service.Service;
      import net.fabricmc.loom.util.service.ServiceFactory;
      import net.fabricmc.loom.util.service.ServiceType;
      import org.gradle.api.provider.Property;
      import org.gradle.api.provider.Provider;

      public final class DownloadManifestFileLogic extends StepLogic<DownloadManifestFileLogic.Options> {
          public static final ServiceType<Options, DownloadManifestFileLogic> TYPE =
              new ServiceType<>(Options.class, DownloadManifestFileLogic.class);

          public interface Options extends Service.Options {
              Property<MinecraftVersionMeta.Download> getDownload();
          }

          public static Provider<Options> createOptions(SetupContext context, MinecraftVersionMeta.Download download) {
              return TYPE.create(context.project(), options -> options.getDownload().set(download));
          }

          public DownloadManifestFileLogic(Options options, ServiceFactory serviceFactory) {
              super(options, serviceFactory);
          }

          @Override
          public void execute(ExecutionContext context) throws IOException {
              MinecraftVersionMeta.Download download = getOptions().getDownload().get();
              Path output = context.setOutput("output");
              String url = download.url();
              String cachedDir = System.getProperty("loom.offline.manifest.dir");
              if (cachedDir != null) {
                  String name = url.substring(url.lastIndexOf('/') + 1);
                  Path cached = Path.of(cachedDir, name);
                  if (Files.exists(cached)) {
                      Files.createDirectories(output.getParent());
                      Files.copy(cached, output, StandardCopyOption.REPLACE_EXISTING);
                      return;
                  }
              }
              context.downloadBuilder(url)
                  .sha1(download.sha1())
                  .downloadPath(output);
          }
      }
      EOF

      javac --release 21 -cp "${src}:${gradle_9}/libexec/gradle/lib/*" -d classes \
        src/dev/architectury/loom/mcpconfig/steplogic/DownloadManifestFileLogic.java

      cp ${src} $out
      chmod u+w $out
      # Reproducibility: sort class entries and pin the zip timestamp when updating the jar.
      (cd classes && find . -name '*.class' -printf '%P\0' | LC_ALL=C sort -z | xargs -0 jar --update --date=1980-02-01T00:00:00Z --file "$out")
    '';
}
