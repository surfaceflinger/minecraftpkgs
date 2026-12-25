import java.io.IOException;
import java.io.InputStream;
import java.nio.file.FileSystems;
import java.nio.file.Files;
import java.nio.file.Path;
import java.nio.file.StandardCopyOption;
import java.nio.file.attribute.BasicFileAttributeView;
import java.nio.file.attribute.FileTime;
import java.time.LocalDateTime;
import java.time.ZoneOffset;
import java.util.Comparator;
import java.util.jar.Attributes;
import java.util.jar.JarEntry;
import java.util.jar.JarFile;
import java.util.jar.JarOutputStream;

// Reproducibility: Gradle's own reproducible archive flags do not cover plugins
// (remap/shadow/NeoForge) that rewrite jars afterward or embed build timestamps.
class NormalizeJar {
    private static final LocalDateTime TIMESTAMP = LocalDateTime.of(1980, 2, 1, 0, 0);

    private static void copyNestedJar(InputStream input, JarOutputStream out) throws IOException {
        Path nested = Files.createTempFile("nested", ".jar");
        try {
            Files.copy(input, nested, StandardCopyOption.REPLACE_EXISTING);
            try (var zip = FileSystems.newFileSystem(nested)) {
                var metadata = zip.getPath("META-INF/architectury-loom-nesting-metadata.json");
                if (Files.exists(metadata)) {
                    // Loom records all three times in the ZIP extra fields.
                    var time = FileTime.from(TIMESTAMP.toInstant(ZoneOffset.UTC));
                    Files.getFileAttributeView(metadata, BasicFileAttributeView.class)
                            .setTimes(time, time, time);
                }
            }
            Files.copy(nested, out);
        } finally {
            Files.delete(nested);
        }
    }

    public static void main(String[] args) throws Exception {
        for (String arg : args) {
            Path file = Path.of(arg);
            Path tmp = Files.createTempFile(file.getParent(), "normalized", ".jar");
            try (var jar = new JarFile(file.toFile());
                    var out = new JarOutputStream(Files.newOutputStream(tmp))) {
                var manifest = jar.getManifest();
                if (manifest != null) {
                    var attributes = manifest.getMainAttributes();
                    attributes.remove(new Attributes.Name("Implementation-Timestamp"));
                    attributes.remove(new Attributes.Name("Timestampe"));
                }
                var entries =
                        jar.stream()
                                .map(JarEntry::getName)
                                .sorted(
                                        Comparator.comparing((String name) ->
                                                        !name.equals(JarFile.MANIFEST_NAME))
                                                .thenComparing(Comparator.naturalOrder()))
                                .toList();
                for (String name : entries) {
                    if (name.startsWith("META-INF/") && name.endsWith(".SF")) {
                        throw new IllegalArgumentException(
                                "Refusing to rewrite signed jar: " + file);
                    }
                    var entry = new JarEntry(name);
                    entry.setTimeLocal(TIMESTAMP);
                    out.putNextEntry(entry);
                    if (name.equals(JarFile.MANIFEST_NAME)) {
                        manifest.write(out);
                    } else {
                        try (var input = jar.getInputStream(jar.getJarEntry(name))) {
                            if (name.startsWith("META-INF/jars/") && name.endsWith(".jar")) {
                                copyNestedJar(input, out);
                            } else {
                                input.transferTo(out);
                            }
                        }
                    }
                    out.closeEntry();
                }
            }
            Files.move(tmp, file, StandardCopyOption.REPLACE_EXISTING);
        }
    }
}
