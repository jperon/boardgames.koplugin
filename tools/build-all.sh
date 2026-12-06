#!/usr/bin/env bash
# Construit UNE fois chaque binaire Stockfish embarque dans le plugin :
#   bin/linux-<arch>/stockfish              (armv7, aarch64, x86_64, i686 ;
#                                           statiques musl via `zig c++`)
#   bin/android-<abi>/libstockfish.so       (arm64-v8a, armeabi-v7a, x86, x86_64,
#                                           NDK stable de nixpkgs, API 21)
# Aucun binaire macOS : pas de chaine macOS sous Linux/Nix, le plugin y cherche
# un `stockfish` du PATH (voir docs/stockfish.md).
#
# Usage : tools/build-all.sh
# Variables : ANDROID_NDK_HOME / ANDROID_NDK_ROOT (NDK deja installe ; sinon on
# utilise `androidenv.composeAndroidPackages { includeNDK = true; }` de
# nixpkgs, comme scoretk : une version STABLE, sans preversion rc).
set -euo pipefail

RACINE="$(cd "$(dirname "$0")/.." && pwd)"
cd "$RACINE"

log() { echo "build-all: $*" >&2; }
die() { echo "build-all: erreur: $*" >&2; exit 1; }

# Les compilations sont longues : on les lance en priorite basse, en local
# comme dans le workflow. Les commandes absentes sont ignorees.
PRIO=()
command -v nice >/dev/null 2>&1 && PRIO+=(nice -n 19)
command -v ionice >/dev/null 2>&1 && PRIO+=(ionice -c3)
run_build() {
  "${PRIO[@]}" tools/build-stockfish11.sh "$@"
}

# Une cible deja present avec la bonne architecture n'est pas recompilée :
# utile pour reprendre une compilation interrompue, sans toucher aux autres.
deja_construit() {
  [ -f "$1" ] || return 1
  machine="$(readelf -h "$1" 2>/dev/null | awk -F: '/Machine/ {print $2}')" || return 1
  case "$machine" in
    *"$2"*) return 0 ;;
    *) return 1 ;;
  esac
}

# --- NDK Android (si aucun NDK n'est deja fourni) ---------------------------
# Meme source que scoretk/flake.nix l.267-274 : composeAndroidPackages avec
# includeNDK = true, donc la version STABLE de nixpkgs (pas une preversion rc).
# Le NDK n'est pas extrait a la main : nix build fournit son dossier final.
if [ -z "${ANDROID_NDK_HOME:-}${ANDROID_NDK_ROOT:-}" ]; then
  log "NDK non fourni : androidenv.composeAndroidPackages (version stable)"
  export NIXPKGS_ALLOW_UNFREE=1
  ndk_expr='let pkgs = import <nixpkgs> { config.allowUnfree = true; config.android_sdk.accept_license = true; }; in (pkgs.androidenv.composeAndroidPackages { includeNDK = true; includeEmulator = false; includeSystemImages = false; includeSources = false; }).ndk-bundle'
  ndk_sortie="$(nix build --impure --no-link --print-out-paths --expr "$ndk_expr")"
  for ndk_candidat in "$ndk_sortie" "$ndk_sortie/libexec/android-sdk/ndk-bundle" \
    "$ndk_sortie"/libexec/android-sdk/ndk/*; do
    if [ -d "$ndk_candidat/toolchains/llvm/prebuilt/linux-x86_64/bin" ]; then
      ANDROID_NDK_HOME="$ndk_candidat"
      break
    fi
  done
  [ -n "${ANDROID_NDK_HOME:-}" ] || die "NDK stable introuvable dans $ndk_sortie"
  export ANDROID_NDK_HOME
  log "NDK : $ANDROID_NDK_HOME"
fi

# Les wrappers clang du NDK utilisent parfois `#!/bin/bash`. Sous Nix ce chemin
# peut etre un lien mort : on corrige les wrappers ET SEULEMENT si le dossier
# est accessible en ecriture (un NDK fourni deja pret n'est pas modifie).
ndk_bin="$ANDROID_NDK_HOME/toolchains/llvm/prebuilt/linux-x86_64/bin"
if [ ! -x /bin/bash ] && [ -d "$ndk_bin" ] && [ -w "$ndk_bin" ]; then
  find "$ndk_bin" -maxdepth 1 -type f -exec \
    sed -i '1s|^#!/bin/bash$|#!/usr/bin/env bash|' {} +
fi

# --- Linux : `zig c++` avec triple musl (paquet nixpkgs zig, en cache) -------
# Aucune chaine croisee n'est recompilee : c'etait la cause du blocage avec
# pkgsCross.*-musl (gcc depuis les sources). Chaque cible n'est faite qu'une
# fois ; le triple est passe par build-stockfish11.sh.
while IFS='|' read -r arch motif; do
  [ -n "$arch" ] || continue
  dest="bin/linux-$arch/stockfish"
  if deja_construit "$dest" "$motif"; then
    log "linux-$arch deja present : $dest"
    continue
  fi
  log "linux-$arch -> $dest (zig c++, musl statique)"
  debut="$(date +%s)"
  nix-shell -p zig --run \
    "${PRIO[*]} tools/build-stockfish11.sh linux-$arch $dest"
  log "linux-$arch termine en $(( $(date +%s) - debut )) s"
done <<'EOF'
armv7|ARM
aarch64|AArch64
x86_64|X86-64
i686|Intel 80386
EOF

# --- Android : quatre ABI, un .so par ABI ----------------------------------
while IFS='|' read -r cible abi motif; do
  [ -n "$cible" ] || continue
  dest="bin/android-$abi/libstockfish.so"
  if deja_construit "$dest" "$motif"; then
    log "$cible deja present : $dest"
    continue
  fi
  log "$cible -> $dest"
  debut="$(date +%s)"
  run_build "$cible" "$dest"
  log "$cible termine en $(( $(date +%s) - debut )) s"
done <<'EOF'
android-arm64-lib|arm64-v8a|AArch64
android-armv7-lib|armeabi-v7a|ARM
android-x86-lib|x86|Intel 80386
android-x86_64-lib|x86_64|X86-64
EOF

log "tous les binaires sont dans bin/"
