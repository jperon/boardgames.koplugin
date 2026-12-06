#!/usr/bin/env bash
# Construit UNE fois chaque binaire Stockfish embarque dans le plugin :
#   bin/linux-<arch>/stockfish              (armv7, aarch64, x86_64, i686 ;
#                                           statiques musl, tous glibc-compatible)
#   bin/android-<abi>/libstockfish.so       (arm64-v8a, armeabi-v7a, x86, x86_64)
# Aucun binaire macOS : pas de chaine macOS sous Linux/Nix, le plugin y cherche
# un `stockfish` du PATH (voir docs/stockfish.md).
#
# Usage : tools/build-all.sh
# Variables : ANDROID_NDK_HOME / ANDROID_NDK_ROOT (NDK deja installe ; sinon le
# NDK,nixpkgs est telecharge/extrait dans un dossier temporaire),
# NDK_PKG (derivation nixpkgs du NDK, par defaut r23).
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
if [ -z "${ANDROID_NDK_HOME:-}${ANDROID_NDK_ROOT:-}" ]; then
  ndk_pkg="${NDK_PKG:-androidenv.androidPkgs.all.packages.ndk-bundle.v23_0_7344513-rc4}"
  log "NDK non fourni : extraction de nixpkgs#$ndk_pkg"
  export NIXPKGS_ALLOW_UNFREE=1
  ndk_zip="$(nix build --impure --no-link --print-out-paths "nixpkgs#$ndk_pkg")"
  ndk_stage="$(mktemp -d)"
  trap 'rm -rf "$ndk_stage"' EXIT
  unzip -q "$ndk_zip" -d "$ndk_stage"
  ANDROID_NDK_HOME="$(find "$ndk_stage" -mindepth 1 -maxdepth 1 -type d -name 'android-ndk-*' | head -1)"
  [ -n "$ANDROID_NDK_HOME" ] || die "NDK introuvable apres extraction de $ndk_zip"
  export ANDROID_NDK_HOME
  log "NDK : $ANDROID_NDK_HOME"
fi

# Les scripts de wrappers clang du NDK utilisent `#!/bin/bash`. Sous Nix, ce
# chemin peut etre un lien mort : on les rend independants du systeme avant
# toute compilation (le NDK extrait reste temporaire).
ndk_bin="$ANDROID_NDK_HOME/toolchains/llvm/prebuilt/linux-x86_64/bin"
if [ ! -x /bin/bash ] && [ -d "$ndk_bin" ]; then
  find "$ndk_bin" -maxdepth 1 -type f -exec \
    sed -i '1s|^#!/bin/bash$|#!/usr/bin/env bash|' {} +
fi

# --- Linux : compilateurs croises musl de nixpkgs ---------------------------
# Les paquets sont fournis par nix-shell (pas de compilateur installe dans le
# systeme) ; chaque cible n'est compilee qu'une fois.
while IFS='|' read -r arch pkg motif; do
  [ -n "$arch" ] || continue
  dest="bin/linux-$arch/stockfish"
  if deja_construit "$dest" "$motif"; then
    log "linux-$arch deja present : $dest"
    continue
  fi
  log "linux-$arch -> $dest ($pkg)"
  nix-shell -p "$pkg" --run \
    "${PRIO[*]} tools/build-stockfish11.sh linux-$arch $dest"
done <<'EOF'
armv7|pkgsCross.armv7l-hf-multiplatform.pkgsStatic.stdenv.cc|ARM
aarch64|pkgsCross.aarch64-multiplatform-musl.stdenv.cc|AArch64
x86_64|pkgsCross.musl64.stdenv.cc|X86-64
i686|pkgsCross.musl32.stdenv.cc|Intel 80386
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
  run_build "$cible" "$dest"
done <<'EOF'
android-arm64-lib|arm64-v8a|AArch64
android-armv7-lib|armeabi-v7a|ARM
android-x86-lib|x86|Intel 80386
android-x86_64-lib|x86_64|X86-64
EOF

log "tous les binaires sont dans bin/"
