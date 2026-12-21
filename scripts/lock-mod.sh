#!/usr/bin/env nix-shell
#!nix-shell -i bash -p nix coreutils gnused jq git patch
set -euo pipefail

usage() {
  echo "Usage: $0 <mod> <mc-version> <loader> [--gradle-wrapper <ver>] [--clean-home]" >&2
  exit 2
}

[ "$#" -lt 3 ] && usage
mod="$1"; mc="$2"; loader="$3"; shift 3
wrapper="9.9.1"
clean_home=0
while [ "$#" -gt 0 ]; do
  case "$1" in
    --gradle-wrapper) wrapper="${2:?missing wrapper version}"; shift 2 ;;
    --clean-home) clean_home=1; shift ;;
    *) usage ;;
  esac
done

repo=$(git rev-parse --show-toplevel)
system=$(nix eval --raw --impure --expr builtins.currentSystem)
mc_slug=${mc//./_}
attr="${repo}#legacyPackages.${system}.\"${mc}\".${loader}.${mod}"
lock_attr="$attr"
if nix eval --json "${attr}" --apply 'd: d.passthru ? lockTarget' 2>/dev/null | grep -q true; then
  lock_attr="${attr}.passthru.lockTarget"
fi

g2n=$(nix build --no-link --print-out-paths "${repo}#gradle2nix")
src=$(nix build --no-link --print-out-paths "${lock_attr}.src")

jdk=""
if nix eval --raw "${lock_attr}.jdk.outPath" >/dev/null 2>&1; then
  jdk=$(nix build --no-link --print-out-paths "${lock_attr}.jdk")
elif nix eval --raw "${lock_attr}.buildJdk.outPath" >/dev/null 2>&1; then
  jdk=$(nix build --no-link --print-out-paths "${lock_attr}.buildJdk")
fi

work="${XDG_CACHE_HOME:-$HOME/.cache}/minecraftpkgs-lock/${mod}-${loader}-${mc_slug}"
rm -rf "$work"
mkdir -p "$work"
cp -r "$src/." "$work/"
chmod -R u+w "$work"

mapfile -t patches < <(nix eval --json "${lock_attr}.patches" 2>/dev/null | jq -r '.[]?' || true)
for p in "${patches[@]}"; do
  if [ ! -e "$p" ] && [[ "$p" == /nix/store/*-source/* ]]; then
    p="${repo}/${p#/nix/store/*-source/}"
  fi
  (cd "$work" && patch -p1 < "$p")
done

post_patch=$(nix eval --raw "${lock_attr}.postPatch" 2>/dev/null || true)
if [ -n "$post_patch" ]; then
  (cd "$work" && eval "$post_patch")
fi

mapfile -t tasks < <(nix eval --json "${lock_attr}" --apply 'd: (d.gradleBuildFlags or []) ++ (d.gradleInstallFlags or [])' | jq -r '.[]')
mapfile -t raw_flags < <(nix eval --json "${lock_attr}.gradleFlags" 2>/dev/null | jq -r '.[]' || true)

gradle_args=("-Djava.net.preferIPv4Stack=true")
for flag in "${raw_flags[@]}"; do
  case "$flag" in
    --offline|-PneoForge.neoFormRuntime.launcherManifestUrl=*) continue ;;
    -Porg.gradle.java.installations.paths=*)
      IFS=',' read -ra jdk_paths <<< "${flag#*=}"
      for jp in "${jdk_paths[@]}"; do
        [ -e "$jp" ] || nix-store --realize "$jp" >/dev/null
      done
      gradle_args+=("$flag")
      ;;
    *) gradle_args+=("$flag") ;;
  esac
done

cmd=("$g2n/bin/gradle2nix" --gradle-wrapper "$wrapper")
for t in "${tasks[@]}"; do
  cmd+=(-t "$t")
done
if [ "${#gradle_args[@]}" -gt 0 ]; then
  cmd+=(-- "${gradle_args[@]}")
fi

echo "Locking ${mod} (${loader} ${mc}) in ${work}..."
clean_gradle_home=""
if [ "$clean_home" -eq 1 ]; then
  clean_gradle_home="${XDG_CACHE_HOME:-$HOME/.cache}/minecraftpkgs-lock/${mod}-${loader}-${mc_slug}-gradle"
  rm -rf "$clean_gradle_home"
  mkdir -p "$clean_gradle_home/wrapper"
  [ -d "$HOME/.gradle/wrapper/dists" ] && ln -s "$HOME/.gradle/wrapper/dists" "$clean_gradle_home/wrapper/dists"
fi
(
  cd "$work"
  [ -n "$jdk" ] && export JAVA_HOME="$jdk"
  [ -n "$clean_gradle_home" ] && export GRADLE_USER_HOME="$clean_gradle_home"
  "${cmd[@]}"
)
[ -n "$clean_gradle_home" ] && rm -rf "$clean_gradle_home"

lock_dest="${repo}/packages/mods/${mod}/locks/${loader}-${mc_slug}.lock"
mkdir -p "$(dirname "$lock_dest")"
cp "$work/gradle.lock" "$lock_dest"
git -C "$repo" add -N "packages/mods/${mod}/locks/${loader}-${mc_slug}.lock"
rm -rf "$work"
echo "Updated ${lock_dest}"
