package dev.minecraftpkgs.globaldatapacks;

import java.nio.file.Files;
import java.nio.file.Path;
import java.util.LinkedHashSet;
import java.util.Set;
import net.minecraft.server.packs.PackType;
import net.minecraft.server.packs.repository.FolderRepositorySource;
import net.minecraft.server.packs.repository.PackRepository;
import net.minecraft.server.packs.repository.PackSource;
import net.minecraft.server.packs.repository.RepositorySource;
import net.minecraft.server.packs.repository.ServerPacksSource;
import net.minecraft.world.level.validation.DirectoryValidator;
import org.spongepowered.asm.mixin.Final;
import org.spongepowered.asm.mixin.Mixin;
import org.spongepowered.asm.mixin.Mutable;
import org.spongepowered.asm.mixin.Shadow;
import org.spongepowered.asm.mixin.injection.At;
import org.spongepowered.asm.mixin.injection.Inject;
import org.spongepowered.asm.mixin.injection.callback.CallbackInfo;

@Mixin(PackRepository.class)
public abstract class PackRepositoryMixin {
    @Mutable
    @Shadow
    @Final
    private Set<RepositorySource> sources;

    @Inject(method = "<init>", at = @At("RETURN"))
    private void minecraftpkgs$addGlobalDatapacks(RepositorySource[] initialSources, CallbackInfo ci) {
        boolean isDataRepo = false;
        for (RepositorySource src : this.sources) {
            if (src instanceof ServerPacksSource) {
                isDataRepo = true;
                break;
            }
        }
        if (!isDataRepo) {
            return;
        }

        Path dir = Path.of(System.getProperty("globalDatapacks.dir", "datapacks"));
        if (!Files.isDirectory(dir)) {
            return;
        }

        Set<RepositorySource> updated = new LinkedHashSet<>(this.sources);
        updated.add(new FolderRepositorySource(
            dir,
            PackType.SERVER_DATA,
            PackSource.WORLD,
            new DirectoryValidator(path -> true)
        ));
        this.sources = updated;
    }
}
