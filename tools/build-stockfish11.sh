#!/usr/bin/env bash
# Compile Stockfish 11 (version classique, ~0,4 a 1,2 Mo, sans reseau NNUE)
# pour une cible donnee. Source : le tag officiel sf_11, telecharge une fois
# dans le cache et verifie par sha256 (epingle ci-dessous).
#
# Usage : tools/build-stockfish11.sh <cible> [destination]
#
#   native        x86-64 de la machine hote (pour l'emulateur KOReader)
#   kobo          ARMv7 hard-float statique (koxtoolchain arm-kobo-linux-gnueabihf)
#   android-arm64 ARM 64 bits, NDK clang, API 21
#   android-armv7 ARM 32 bits, NDK clang, API 21
#   generique     chaine et drapeaux fournis par l'appelant via les variables
#                 CXX, ARCH, COMP, EXTRACXXFLAGS, EXTRALDFLAGS (Kindle,
#                 PocketBook, reMarkable, ...). Voir l'exemple en fin de --help.
#
# La destination (defaut ./stockfish-<cible>) doit rester <= 3 Mo et porter
# l'architecture attendue (readelf -h), sinon le script echoue.
set -euo pipefail

SF11_TAG="sf_11"
SF11_URL="https://github.com/official-stockfish/Stockfish/archive/refs/tags/sf_11.tar.gz"
SF11_SHA256="802261cc601b67bed00c0ef7d21e2125959630f0852a06db9fc9bd74f440b199"
SF11_DIR_NAME="Stockfish-sf_11"
SF11_MAX_SIZE=$((3 * 1024 * 1024))

# Cibles documentees (utilisees aussi par le test).
SF11_CIBLES="native kobo android-arm64 android-armv7 generique"

# Drapeaux de link Android. Par defaut : PIE dynamique avec libc++ statique
# (obligatoire pour Android 5+, depend seulement de libc/libm/libdl, presents
# sur tout appareil). Le tout-statique (-static) produit un EXEC non-PIE que
# les Android recents refusent (et -static-pie echoue sur pthread_atfork avec
# le NDK r26b) : definir SF11_ANDROID_STATIC=1 pour forcer -static.
if [ -n "${SF11_ANDROID_STATIC:-}" ]; then
  SF11_ANDROID_LDFLAGS="-static"
else
  SF11_ANDROID_LDFLAGS="-static-libstdc++"
fi

log() { echo "build-stockfish11: $*" >&2; }
die() { echo "build-stockfish11: erreur: $*" >&2; exit 1; }

# poser_destination <binaire> <destination> : verifie la taille, copie, rend
# executable puis affiche le type. La commande `file` n'est appelee que si
# elle existe : sur une machine sans `file`, son absence ne doit pas faire
# echouer le script (readelf, toujours utilise, suffit a identifier le binaire).
poser_destination() {
  src_bin="$1"; dst="$2"
  [ -f "$src_bin" ] || die "le binaire compile est introuvable ($src_bin)"
  taille="$(wc -c < "$src_bin" | tr -d ' ')"
  mo=$((taille / 1024))
  log "taille : $taille octets (~${mo} Kio)"
  if [ "$taille" -gt "$SF11_MAX_SIZE" ]; then
    die "$src_bin depasse 3 Mo ($taille octets) : binaire inhabituel"
  fi
  mkdir -p "$(dirname "$dst")"
  cp "$src_bin" "$dst"
  chmod 755 "$dst"
  log "installe : $dst"
  if command -v file >/dev/null 2>&1; then
    file "$dst" >&2
  else
    log "commande 'file' absente : type non affiche (readelf ci-dessous)"
  fi
  readelf -h "$dst" | awk -F: '/Class|Machine/ {print}' >&2
}

usage() {
  cat <<EOF
Usage : tools/build-stockfish11.sh <cible> [destination]

Compile Stockfish 11 (${SF11_TAG}) pour <cible>. La source est telechargee une
seule fois dans \${XDG_CACHE_HOME:-\$HOME/.cache}/boardgames-stockfish11/ et
verifiee par sha256 ; une archive alteree est refusee.

Cibles :
  native        x86-64 de la machine (emulateur KOReader)
  kobo          ARMv7 hard-float statique (koxtoolchain)
  android-arm64 ARM 64 bits NDK clang, API 21
  android-armv7 ARM 32 bits NDK clang, API 21
  generique     chaine fournie par l'appelant (voir exemple)

Destination par defaut : ./stockfish-<cible>.
Variables reconnues : SF11_TARBALL (archive locale, court-circuite le cache ;
sert aux tests), XDG_CACHE_HOME, ANDROID_NDK_HOME / ANDROID_NDK_ROOT,
KOBO_TOOLCHAIN_PREFIX (defaut arm-kobo-linux-gnueabihf), KOBO_TOOLCHAIN_BIN
(dossier bin du koxtoolchain, ajoute au PATH si le prefixe n'y est pas),
SF11_ANDROID_STATIC=1 (forcer le link Android tout-statique au lieu de la PIE
dynamique par defaut).

Exemple de cible generique (Kindle : arm-kindle5-linux-gnueabi, soft-float) :
  ARCH=armv7 COMP=gcc \\
  CXX=arm-kindle5-linux-gnueabi-g++ \\
  EXTRALDFLAGS="-static" \\
  tools/build-stockfish11.sh generique ./stockfish-kindle
EOF
}

# --- Arguments ---------------------------------------------------------------

if [ $# -eq 0 ]; then
  usage
  exit 1
fi

case "${1:-}" in
  -h|--help) usage; exit 0 ;;
esac

cible="$1"
dest="${2:-./stockfish-$cible}"

case " $SF11_CIBLES " in
  *" $cible "*) : ;;
  *) die "cible inconnue '$cible' (connues : $SF11_CIBLES)" ;;
esac

# --- Mode test hors-ligne ----------------------------------------------------
# SF11_TEST_BINAIRE=<fichier> : ce fichier tient lieu de resultat de
# compilation. Le script saute telechargement, extraction et compilation et
# n'exerce que la pose de la destination (utilise par
# test/test_build_stockfish11.sh pour verifier, entre autres, l'absence de la
# commande `file`).
if [ -n "${SF11_TEST_BINAIRE:-}" ]; then
  poser_destination "$SF11_TEST_BINAIRE" "$dest"
  exit 0
fi

# --- Telechargement / cache + verification sha256 ----------------------------

cache_dir="${XDG_CACHE_HOME:-$HOME/.cache}/boardgames-stockfish11"
tarball="${SF11_TARBALL:-$cache_dir/${SF11_TAG}.tar.gz}"

sha_fichier() {
  if command -v sha256sum >/dev/null 2>&1; then
    sha256sum "$1" | awk '{print $1}'
  elif command -v shasum >/dev/null 2>&1; then
    shasum -a 256 "$1" | awk '{print $1}'
  else
    die "aucun outil sha256 (sha256sum/shasum) disponible"
  fi
}

verifier_archive() {
  [ -f "$1" ] || die "archive introuvable : $1"
  got="$(sha_fichier "$1")"
  if [ "$got" != "$SF11_SHA256" ]; then
    die "sha256 invalide pour $1
  attendu : $SF11_SHA256
  obtenu  : $got
archive refusee (elle ne correspond pas au tag officiel ${SF11_TAG})."
  fi
  log "sha256 verifie : $got"
}

if [ -n "${SF11_TARBALL:-}" ]; then
  log "archive fournie par SF11_TARBALL : $tarball"
  verifier_archive "$tarball"
else
  mkdir -p "$cache_dir"
  if [ -f "$tarball" ]; then
    if ! (verifier_archive "$tarball" 2>/dev/null); then
      log "archive en cache invalide, re-telechargement"
      rm -f "$tarball"
    fi
  fi
  if [ ! -f "$tarball" ]; then
    log "telechargement de $SF11_URL"
    tmp_dl="$(mktemp)"
    if command -v curl >/dev/null 2>&1; then
      curl -fsSL -o "$tmp_dl" "$SF11_URL" || die "telechargement echoue"
    elif command -v wget >/dev/null 2>&1; then
      wget -q -O "$tmp_dl" "$SF11_URL" || die "telechargement echoue"
    else
      die "aucun outil de telechargement (curl/wget) disponible"
    fi
    mv "$tmp_dl" "$tarball"
    verifier_archive "$tarball"
  fi
fi

# --- Extraction dans un dossier temporaire (jamais dans le cache) ------------

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

tar xzf "$tarball" -C "$tmp"
src="$tmp/$SF11_DIR_NAME/src"
[ -f "$src/Makefile" ] || die "Makefile introuvable apres extraction ($src)"

# --- Aides cible -------------------------------------------------------------

make_sf() { make -C "$src" "$@"; }

strip_pour() { # $1 = binaire de strip, $2 = fichier
  if [ -n "$1" ] && command -v "$1" >/dev/null 2>&1; then
    "$1" "$2"
  else
    strip "$2" 2>/dev/null || log "strip ignore (outil absent)"
  fi
}

# attente_machine <fichier> <motif readelf> : echoue si la machine ne correspond pas.
attente_machine() {
  fichier="$1"; motif="$2"
  ligne_machine="$(readelf -h "$fichier" | awk -F: '/Machine/ {print $2}')"
  case "$ligne_machine" in
    *"$motif"*) log "architecture :$ligne_machine" ;;
    *) die "architecture inattendue pour $1 (attendu '$motif', lu '$ligne_machine')" ;;
  esac
}

build="$src/stockfish"

case "$cible" in
  native)
    log "cible native : ARCH=x86-64 COMP=gcc"
    make_sf build ARCH=x86-64 COMP=gcc
    strip_pour strip "$build"
    attente_machine "$build" "X86-64"
    # Verification fonctionnelle : handshake UCI puis bench court.
    id="$(printf 'uci\nquit\n' | "$build" | awk '/^id name / {print; exit}')"
    log "handshake uci : $id"
    case "$id" in
      "id name Stockfish 11"*) : ;;
      *) die "le binaire natif ne s'annonce pas 'Stockfish 11' (lu : '$id')" ;;
    esac
    log "bench court..."
    "$build" bench 1 1 1 | tail -3 >&2
    ;;
  kobo)
    prefix="${KOBO_TOOLCHAIN_PREFIX:-arm-kobo-linux-gnueabihf}"
    cxx="${prefix}-g++"
    if ! command -v "$cxx" >/dev/null 2>&1 && [ -n "${KOBO_TOOLCHAIN_BIN:-}" ]; then
      PATH="$KOBO_TOOLCHAIN_BIN:$PATH"
    fi
    command -v "$cxx" >/dev/null 2>&1 \
      || die "$cxx introuvable dans le PATH (definir KOBO_TOOLCHAIN_BIN ou ajouter le bin du koxtoolchain au PATH)"
    log "cible kobo : ARCH=armv7, $cxx, hard-float statique"
    make_sf build ARCH=armv7 COMP=gcc CXX="$cxx" \
      EXTRACXXFLAGS="-mfloat-abi=hard" \
      EXTRALDFLAGS="-mfloat-abi=hard -static"
    strip_pour "${prefix}-strip" "$build"
    attente_machine "$build" "ARM"
    abi="$(readelf -A "$build" | grep 'Tag_ABI_VFP_args' || true)"
    log "attribut ABI : ${abi:-aucun}"
    echo "$abi" | grep -q 'VFP registers' \
      || die "binaire kobo non hard-float (Tag_ABI_VFP_args absent ou inattendu)"
    [ "$(readelf -d "$build" 2>/dev/null | grep -c NEEDED)" -eq 0 ] \
      || die "binaire kobo non statique (bibliotheques dynamiques requises)"
    ;;
  android-arm64)
    ndk="${ANDROID_NDK_HOME:-${ANDROID_NDK_ROOT:-}}"
    [ -n "$ndk" ] || die "ANDROID_NDK_HOME ou ANDROID_NDK_ROOT non defini"
    bin="$ndk/toolchains/llvm/prebuilt/linux-x86_64/bin"
    cxx="$bin/aarch64-linux-android21-clang++"
    [ -x "$cxx" ] || die "$cxx introuvable"
    log "cible android-arm64 : ARCH=general-64, $cxx"
    # COMP=clang + OS=Android : OS=Android coupe -lpthread et ajoute -fPIE/-pie,
    # et ARCH!=armv7 evite la branche -march=armv7-a (invalide pour aarch64).
    # KERNEL=OpenBSD coupe le -latomic inutile de la branche clang (absent du NDK).
    make_sf build ARCH=general-64 COMP=clang CXX="$cxx" OS=Android KERNEL=OpenBSD \
      EXTRALDFLAGS="$SF11_ANDROID_LDFLAGS"
    strip_pour "$bin/llvm-strip" "$build"
    attente_machine "$build" "AArch64"
    ;;
  android-armv7)
    ndk="${ANDROID_NDK_HOME:-${ANDROID_NDK_ROOT:-}}"
    [ -n "$ndk" ] || die "ANDROID_NDK_HOME ou ANDROID_NDK_ROOT non defini"
    bin="$ndk/toolchains/llvm/prebuilt/linux-x86_64/bin"
    cxx="$bin/armv7a-linux-androideabi21-clang++"
    [ -x "$cxx" ] || die "$cxx introuvable"
    log "cible android-armv7 : ARCH=armv7, $cxx"
    make_sf build ARCH=armv7 COMP=clang CXX="$cxx" OS=Android KERNEL=OpenBSD \
      EXTRALDFLAGS="$SF11_ANDROID_LDFLAGS"
    strip_pour "$bin/llvm-strip" "$build"
    attente_machine "$build" "ARM"
    ;;
  generique)
    [ -n "${CXX:-}" ] || die "generique : CXX doit etre defini"
    [ -n "${ARCH:-}" ] || die "generique : ARCH doit etre defini"
    log "cible generique : ARCH=$ARCH CXX=$CXX"
    make_sf build \
      ARCH="$ARCH" \
      ${COMP:+COMP="$COMP"} \
      CXX="$CXX" \
      EXTRACXXFLAGS="${EXTRACXXFLAGS:-}" \
      EXTRALDFLAGS="${EXTRALDFLAGS:-}"
    strip_pour "${STRIP:-strip}" "$build"
    ;;
esac

# --- Installation de la destination -----------------------------------------

poser_destination "$build" "$dest"
exit 0
