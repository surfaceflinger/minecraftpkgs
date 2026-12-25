// Placed in Fabric Loader's discovery package to access package-private ModDiscoverer and
// ModResolver.
package net.fabricmc.loader.impl.discovery;

import com.google.gson.Gson;

import net.fabricmc.api.EnvType;
import net.fabricmc.loader.api.metadata.ModDependency;
import net.fabricmc.loader.impl.FabricLoaderImpl;
import net.fabricmc.loader.impl.game.minecraft.MinecraftGameProvider;
import net.fabricmc.loader.impl.launch.knot.Knot;
import net.fabricmc.loader.impl.metadata.BuiltinModMetadata;
import net.fabricmc.loader.impl.metadata.DependencyOverrides;
import net.fabricmc.loader.impl.metadata.VersionOverrides;
import net.fabricmc.loader.impl.util.log.Log;

import java.io.InputStreamReader;
import java.nio.file.Path;
import java.util.ArrayList;
import java.util.Collection;
import java.util.HashMap;
import java.util.List;
import java.util.Locale;
import java.util.Set;

class FabricCheck {
    record Pack(
            String minecraftVersion,
            String loaderVersion,
            String side,
            String configDir,
            List<String> jars,
            Set<String> ignoreMissing) {}

    public static void main(String[] args) throws Exception {
        var json = new Gson();
        var pack = json.fromJson(new InputStreamReader(System.in), Pack.class);
        // Keep Fabric Loader log lines off stdout, which carries the JSON mixin map back to Python.
        var output = System.out;
        System.setOut(System.err);
        System.setProperty("fabric.log.level", "warn");
        Log.configureBuiltin(false, true);
        var side = EnvType.valueOf(pack.side.toUpperCase(Locale.ROOT));
        // Constructed solely to initialize Fabric Loader's static side/environment state without
        // starting Minecraft.
        new Knot(side);
        var loader = FabricLoaderImpl.INSTANCE;
        loader.setGameProvider(
                new MinecraftGameProvider() {
                    @Override
                    public Collection<BuiltinMod> getBuiltinMods() {
                        var mods = new ArrayList<BuiltinMod>();
                        mods.add(
                                new BuiltinMod(
                                        List.of(),
                                        new BuiltinModMetadata.Builder(
                                                        "minecraft", pack.minecraftVersion)
                                                .build()));
                        if (pack.loaderVersion != null) {
                            mods.add(
                                    new BuiltinMod(
                                            List.of(),
                                            new BuiltinModMetadata.Builder(
                                                            "fabricloader", pack.loaderVersion)
                                                    .build()));
                        }
                        return mods;
                    }
                });
        var configDir = Path.of(pack.configDir);
        var discovery =
                new ModDiscoverer(new VersionOverrides(), new DependencyOverrides(configDir));
        discovery.addCandidateFinder(
                out -> pack.jars.forEach(jar -> out.accept(Path.of(jar), false)));
        var disabled = new HashMap<String, Set<ModCandidateImpl>>();
        var candidates = discovery.discoverMods(loader, disabled);
        // ignoreMissing only excuses absent mods; installed mods still have their versions checked.
        for (var mod : candidates) {
            pack.ignoreMissing.remove(mod.getId());
            pack.ignoreMissing.removeAll(mod.getProvides());
        }
        if (!pack.ignoreMissing.isEmpty()) {
            for (var mod : candidates) {
                var deps = new ArrayList<>(mod.getDependencies());
                if (deps.removeIf(
                        dep ->
                                dep.getKind() == ModDependency.Kind.DEPENDS
                                        && pack.ignoreMissing.contains(dep.getModId()))) {
                    mod.getMetadata().setDependencies(deps);
                }
            }
        }
        var mixins = new HashMap<String, Collection<String>>();
        for (var mod : ModResolver.resolve(candidates, side, disabled)) {
            if (mod.isBuiltin()) continue;
            var configs = mod.getMetadata().getMixinConfigs(side);
            if (configs.isEmpty() && mod.getMetadata().getJars().isEmpty()) continue;
            // Fabric deduplicates identical nested jars even when parents use different paths.
            var file = mod.isRoot() ? mod.getPaths().getFirst() : mod.copyToDir(configDir, false);
            mixins.put(file.toString(), configs);
        }
        output.println(json.toJson(mixins));
    }
}
