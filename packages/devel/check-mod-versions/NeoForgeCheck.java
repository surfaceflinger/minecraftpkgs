import com.google.gson.Gson;

import net.neoforged.jarjar.metadata.MetadataIOHandler;
import net.neoforged.jarjar.selection.JarSelector;

import org.apache.maven.artifact.versioning.DefaultArtifactVersion;
import org.apache.maven.artifact.versioning.VersionRange;

import java.io.ByteArrayInputStream;
import java.io.InputStream;
import java.io.InputStreamReader;
import java.nio.charset.StandardCharsets;
import java.util.ArrayList;
import java.util.HashMap;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.Optional;
import java.util.Set;
import java.util.stream.Collectors;

class NeoForgeCheck {
    record Pack(
            String minecraftVersion,
            String loader,
            String loaderVersion,
            String side,
            Set<String> ignoreMissing,
            List<Jar> jars) {}

    record Mod(String id, String version, List<Dependency> dependencies) {}

    record Dependency(
            String modId, String type, String side, String versionRange, String ordering) {
        Dependency {
            type = type == null ? "required" : type.toLowerCase(Locale.ROOT);
            if (side == null) side = "BOTH";
        }

        void check(String source, Pack pack, Map<String, String> versions, List<String> errors)
                throws Exception {
            if (!Set.of("required", "optional", "incompatible", "discouraged").contains(type)
                    || !Set.of("CLIENT", "SERVER", "BOTH").contains(side)
                    || modId == null
                    || (ordering != null
                            && !Set.of("BEFORE", "AFTER", "NONE").contains(ordering))) {
                throw new IllegalArgumentException(source + "invalid dependency " + this);
            }
            var range =
                    versionRange == null ? null : VersionRange.createFromVersionSpec(versionRange);
            if (!side.equals("BOTH") && !side.equalsIgnoreCase(pack.side)) return;
            String version = versions.get(modId);
            if (version == null) {
                if (type.equals("required") && !pack.ignoreMissing.contains(modId)) {
                    errors.add(source + "missing required dependency '" + modId + "'");
                }
                return;
            }
            // NeoForge uses "0.0NONE" for unspecified versions, which satisfies any version range.
            boolean matches =
                    range == null
                            || version.equals("0.0NONE")
                            || range.containsVersion(new DefaultArtifactVersion(version));
            String target =
                    "'"
                            + modId
                            + "' "
                            + (range == null ? "*" : versionRange)
                            + ", found "
                            + version;
            switch (type) {
                case "required", "optional" -> {
                    if (!matches) errors.add(source + "requires " + target);
                }
                case "incompatible" -> {
                    if (matches) errors.add(source + "incompatible with " + target);
                }
                case "discouraged" -> {
                    if (matches) System.err.println(source + "discourages " + target);
                }
            }
        }
    }

    record Mixin(String config, List<String> requiredMods) {}

    record Jar(
            String file,
            List<Mod> mods,
            boolean requiresKlf,
            boolean providesKlf,
            List<Mixin> mixins,
            String metadata,
            Map<String, Jar> nested) {
        @Override
        public String toString() {
            return file;
        }

        String id() {
            return mods.isEmpty() ? file : mods.stream().map(Mod::id).collect(Collectors.joining());
        }

        Optional<InputStream> resource(String path) {
            if (metadata == null) return Optional.empty();
            var input = new ByteArrayInputStream(metadata.getBytes(StandardCharsets.UTF_8));
            // JarSelector treats unreadable metadata as an absent dependency list.
            if (MetadataIOHandler.fromStream(input).isEmpty()) {
                throw new IllegalArgumentException(file + ": invalid " + path);
            }
            input.reset();
            return Optional.of(input);
        }
    }

    public static void main(String[] args) throws Exception {
        System.setProperty("slf4j.internal.verbosity", "ERROR");
        var json = new Gson();
        var pack = json.fromJson(new InputStreamReader(System.in), Pack.class);
        // Resolve JarJar selections before checking mod IDs, language loaders, mixins, and
        // dependencies.
        var jars = new ArrayList<>(pack.jars);
        if (jars.stream().anyMatch(jar -> jar.metadata != null)) {
            jars.addAll(
                    JarSelector.detectAndSelect(
                            pack.jars,
                            Jar::resource,
                            (jar, path) -> Optional.of(jar.nested.get(path)),
                            Jar::id,
                            failures ->
                                    new IllegalArgumentException(
                                            "JarJar resolution failed: " + failures)));
        }
        var versions = new HashMap<String, String>();
        versions.put("minecraft", pack.minecraftVersion);
        if (pack.loaderVersion != null) versions.put(pack.loader, pack.loaderVersion);
        for (var jar : jars) {
            for (var mod : jar.mods) {
                // FML requires lowercase mod IDs (2-64 chars, dot-separated segments) and
                // numeric-leading versions.
                if (!mod.id.matches("(?=.{2,64}$)[a-z][a-z0-9_]*(\\.[a-z][a-z0-9_]*)*")
                        || !mod.version.matches("\\d+.*")) {
                    throw new IllegalArgumentException(
                            jar.file
                                    + ": invalid mod ID or version: "
                                    + mod.id
                                    + " "
                                    + mod.version);
                }
                if (versions.put(mod.id, mod.version) != null) {
                    throw new IllegalArgumentException(
                            jar.file + ": duplicate mod ID '" + mod.id + "'");
                }
            }
        }
        var mixins = new HashMap<String, List<String>>();
        var errors = new ArrayList<String>();
        boolean hasKlf = jars.stream().anyMatch(Jar::providesKlf);
        for (var jar : jars) {
            if (jar.requiresKlf && !hasKlf) {
                errors.add(jar.file + ": missing language loader 'klf' (KotlinLangForge)");
            }
            mixins.put(
                    jar.file,
                    jar.mixins.stream()
                            .filter(m ->
                                    m.requiredMods == null
                                            || versions.keySet().containsAll(m.requiredMods))
                            .map(Mixin::config)
                            .toList());
            for (var mod : jar.mods) {
                for (var dep : mod.dependencies) {
                    dep.check(jar.file + " (" + mod.id + "): ", pack, versions, errors);
                }
            }
        }
        if (!errors.isEmpty()) throw new IllegalArgumentException(String.join("\n", errors));
        System.out.println(json.toJson(mixins));
    }
}
