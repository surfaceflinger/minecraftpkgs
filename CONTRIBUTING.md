# Contributing

## Prerequisites

- Nix with flakes enabled (`experimental-features = nix-command flakes`).
- Unfree packages (such as Sodium's PolyForm Shield or All Rights Reserved mods/packs) require `NIXPKGS_ALLOW_UNFREE=1` with `--impure`, or an explicit allowlist in your Nix configuration.

## Quick Verification Commands

```sh
# Format and lint all supported file formats (.nix, .py, .go, .java, .json, .toml, .md)
nix fmt

# Run all flake checks (formatting, modpack evaluation/integration, verifier unit tests, pack assets, Prism export)
NIXPKGS_ALLOW_UNFREE=1 nix flake check --impure

# Fast evaluation-only check across all packages and checks
NIXPKGS_ALLOW_UNFREE=1 nix flake check --no-build --impure

# Build and run Go unit tests for mk-servers-dat
nix build .#mk-servers-dat --no-link

# Run Python unit tests directly from the repo root (tests also work from any CWD when invoked by path)
CHECK_BIN=$(nix build .#check-mod-versions --no-link --print-out-paths)/bin
JDK_BIN=$(nix build .#gradleJdk25 --no-link --print-out-paths)/bin
PATH="$CHECK_BIN:$JDK_BIN:$PATH" python3 -m unittest discover -s tests -v
```

`nix fmt` is powered by `treefmt-nix` and runs `deadnix`, `statix`, `nixfmt`, `ruff` (check + format), `gofmt`, `google-java-format`, `taplo`, and `prettier`. Checked-in `.lock` files, `.patch` files, and vendored Ploceus JSON (`builders/ploceus/osl-versions/*.json`) are excluded automatically. The three `.jq` filter files under `lib/` have no standard formatter and are maintained by hand.

## Adding or Updating a Mod

See [docs/USAGE.md](docs/USAGE.md#adding-or-updating-a-mod) for the full step-by-step workflow and [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) for how builders and caches fit together. Key points:

1. Create or update `packages/mods/<name>/default.nix` with `common.license`, `common.purpose`, and `versions."<mc>"`.
2. Track new files with `git add -N <path>` so Nix flakes can see them.
3. Generate or update the lockfile with `./scripts/lock-mod.py <name> <mc> <loader>`.
   - Do not run two Loom lock runs for the same Minecraft version in parallel (they share `~/.gradle/caches/fabric-loom/<ver>/`).
   - Pass `--clean-home` if an offline build misses transitive artifacts that were already cached in your local `~/.gradle`.
4. Put multi-line upstream edits in checked-in patches under `packages/mods/<name>/patches/` rather than long `postPatch` scripts.
5. Verify offline with `nix build .#<name>-<loader>-<mc_slug>` and `NIXPKGS_ALLOW_UNFREE=1 nix flake check --no-build --impure`.
6. Check loader-specific build notes under `docs/devel/` (`Stonecutter.md`, `NFRT.md`, `NeoGradle.md`, `Architectury.md`, `Fuzs.md`, `EMF.md`, `CreativeCore.md`, `CrashAssistant.md`, `e4mc.md`, `PrebuiltSources.md`).

## Adding Resourcepacks, Datapacks, or Modpacks

- **Resourcepacks / datapacks**: add `packages/{resourcepacks,datapacks}/<name>/default.nix` with `common.license` and `versions."<mc>"` (`version`, `src`, optional `subdir`, `licenseFile`, `allowIncompatible`, `postPatch`). Build and verify with `nix build .#<name>-{resourcepack,datapack}-<mc_slug>`.
- **Feature mixins / modpacks**: add `modules/features/<name>.nix` or `packages/packs/<name>/default.nix`. Both are auto-discovered into `modpackModules`; packs are also exposed under `modpackConfigurations.<name>` and `<name>-{mrpack,zip,server}`. Verify `.zip` and `.server` builds and optionally run `.server.smokeTest` for a full offline server boot check.

## Commit Messages

Use `<scope>: <summary>` with a lowercase imperative summary and no trailing period (wrap body lines at 72 columns):

- **Under `packages/`**: omit the leading `packages/` prefix (`mods/`, `loaders/`, `resourcepacks/`, `datapacks/`, `packs/`, `devel/`). Use `init at <version>` for new packages and `<old> -> <new>` for version bumps.
- **Everywhere else**: use the path from the repo root without the file extension for single files, or the directory when touching multiple files in one area.
- **Root files / flake**: use the filename without extension (`flake:`, `README:`, `CONTRIBUTING:`, `AGENTS:`).

Examples:

```text
mods/sodium: 0.9.4+26.3 -> 0.9.5+26.3
mods/ferrite-core: init at 9.0.0
loaders/neoforge: 26.3.0.119 -> 26.3.0.125
resourcepacks/sodium-translations: 9.5.0 -> 9.6.0
datapacks/more-matchas-delight: fix 26.3 recipe unlock predicates
packs/nat: drop controlify and enable Vulkan
devel/mk-servers-dat: validate empty server IP
builders/common: set CI=true for NFRT builds
lib/helpers/NormalizeJar: rewrite
lib/modpack/mrpack: extract from mkModpack
modules/features/delight: inherit matcha-flavoured datapack requirements
scripts/modrinth-utils: rewrite in Python
tests/test_modpack: split by domain with capability names
docs/ARCHITECTURE: document deferred options.txt contract
flake: update lock
```

## Before Opening a PR

1. Run `nix fmt` and review the diff.
2. Run `NIXPKGS_ALLOW_UNFREE=1 nix flake check --impure`.
3. Rebuild any mods, loaders, assets, or packs you modified.
4. Keep changes focused and linear: prefer explicit, readable steps over clever abstractions, and add comments only to explain non-obvious invariants or why a workaround exists.
