#!/usr/bin/env bash
# Compile Stockfish 11 (version classique, ~0,4 a 1,2 Mo, sans reseau NNUE)
# pour une cible donnee. Source : le tag officiel sf_11, telecharge une fois
# dans le cache et verifie par sha256 (epingle ci-dessous).
#
# Usage : tools/build-stockfish11.sh <cible> [destination]
#
#   native        x86-64 de la machine hote (pour l'emulateur KOReader)
#   linux-armv7   ARMv7 hard-float STATIQUE musl (remplace l'ancienne cible kobo,
#                 meme binaire, sans doublon)
#   linux-aarch64 AArch64 STATIQUE musl
#   linux-x86_64  x86-64 STATIQUE musl
#   linux-i686    i686 STATIQUE musl
#   android-arm64 ARM 64 bits, NDK clang, API 21 (executable PIE)
#   android-armv7 ARM 32 bits, NDK clang, API 21 (executable PIE)
#   android-arm64-lib, android-armv7-lib, android-x86-lib, android-x86_64-lib
#                 bibliotheque partagee libstockfish.so pour les QUATRE ABI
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
SF11_CIBLES="native linux-armv7 linux-aarch64 linux-x86_64 linux-i686 android-arm64 android-armv7 android-arm64-lib android-armv7-lib android-x86-lib android-x86_64-lib generique"

# Patch C ajoutant l'entree `stockfish_uci_main(int, int)` (dlopen sur Android).
# Il n'est applique QU'aux cibles *-lib : les executables restent ceux du tag.
SF11_PATCH="$(cd "$(dirname "$0")" && pwd)/stockfish11-uci-entry.patch"
SF11_PATCH_SHA256="9bc6e5ffc2b3bd691aeff792d1c8232796a2468122206b5cb3e70f5994a17e86"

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
  linux-armv7   ARMv7 hard-float statique musl (ex-cible kobo)
  linux-aarch64 AArch64 statique musl
  linux-x86_64  x86-64 statique musl
  linux-i686    i686 statique musl
  android-arm64 ARM 64 bits NDK clang, API 21 (executable PIE)
  android-armv7 ARM 32 bits NDK clang, API 21 (executable PIE)
  android-arm64-lib  bibliotheque partagee AArch64 (api 21, libc++ statique)
  android-armv7-lib  bibliotheque partagee ARMv7 (api 21, libc++ statique)
  android-x86-lib    bibliotheque partagee x86 (api 21, libc++ statique)
  android-x86_64-lib bibliotheque partagee x86-64 (api 21, libc++ statique)
  generique     chaine fournie par l'appelant (voir exemple)

Destination par defaut : ./stockfish-<cible>.
Variables reconnues : SF11_TARBALL (archive locale, court-circuite le cache ;
sert aux tests), XDG_CACHE_HOME, ANDROID_NDK_HOME / ANDROID_NDK_ROOT,
SF11_ANDROID_STATIC=1 (forcer le link Android tout-statique au lieu de la PIE
dynamique par defaut).

Les cibles linux-* attendent les compilateurs croises musl de nixpkgs dans le
PATH (nix-shell -p pkgsCross.<...>.stdenv.cc) :
  linux-armv7   armv7l-unknown-linux-musleabihf-g++  (pkgsStatic de armv7l-hf-multiplatform)
  linux-aarch64 aarch64-unknown-linux-musl-g++       (aarch64-multiplatform-musl)
  linux-x86_64  x86_64-unknown-linux-musl-g++        (musl64)
  linux-i686    i686-unknown-linux-musl-g++          (musl32)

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

# Le patch C n'est applique qu'aux cibles bibliotheque, sur une source fraichement
# extraite du tag sf_11 (deja verifie plus haut). Son empreinte est epinglee :
# une modification locale du patch est refusee au lieu de produire un .so
# different de celui qui a ete verifie sur l'appareil.
appliquer_patch_uci() {
  [ -f "$SF11_PATCH" ] || die "patch UCI introuvable : $SF11_PATCH"
  patch_sha="$(sha_fichier "$SF11_PATCH")"
  [ "$patch_sha" = "$SF11_PATCH_SHA256" ] \
    || die "sha256 du patch UCI invalide (attendu $SF11_PATCH_SHA256, lu $patch_sha)"
  log "patch UCI verifie : $patch_sha"
  patch -p1 -d "$tmp/$SF11_DIR_NAME" --batch --forward < "$SF11_PATCH" \
    || die "application du patch UCI impossible (source : $SF11_TAG)"
}

# Une bibliotheque Android ne doit dependre que de Bionic (et eventuellement
# de liblog) : une dependance vers libc++_shared.so, par exemple, casserait le
# chargement sur un appareil ou le plugin est installe sans APK specificique.
verifier_bibliotheque() {
  fichier="$1"
  if command -v readelf >/dev/null 2>&1; then :; else die "readelf requis"; fi
  # On capture d'abord : avec `pipefail`, un grep -q qui ferme le tube ferait
  # echouer readelf par SIGPIPE (code 141) et le script refuserait un .so
  # pourtant valide.
  symboles="$(readelf --dyn-syms -W "$fichier")"
  case "$symboles" in
    *" stockfish_uci_main"*) : ;;
    *) die "symbole C stockfish_uci_main absent de $fichier" ;;
  esac
  needed="$(readelf -d -W "$fichier" | sed -n 's/.*(NEEDED).*\[\([^]]*\)\].*/\1/p' | sort -u | tr '\n' ' ')"
  for lib in $needed; do
    case "$lib" in
      libc.so|libc.so.*|libm.so|libm.so.*|libdl.so|libdl.so.*|liblog.so|liblog.so.*) : ;;
      *) die "dependance dynamically chargee inattendue : $lib" ;;
    esac
  done
  log "NEEDED : ${needed:-aucun}"
  log "symbole stockfish_uci_main exporte"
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
  linux-armv7|linux-aarch64|linux-x86_64|linux-i686)
    # Un seul binaire par architecture, statique musl : glibc ancienne (Kobo,
    # Kindle, PocketBook, reMarkable) ou moderne (Linux de bureau, AppImage)
    # lisent le meme fichier. L'ancienne cible `kobo` etait ce meme ARMv7
    # hard-float : elle devient `linux-armv7`, sans doublon ni repli legacy.
    case "$cible" in
      linux-armv7)
        prefix="armv7l-unknown-linux-musleabihf"
        make_arch="armv7"; motif="ARM"
        drapeaux_arch="-march=armv7-a -mfloat-abi=hard"
        ;;
      linux-aarch64)
        prefix="aarch64-unknown-linux-musl"
        make_arch="general-64"; motif="AArch64"
        drapeaux_arch=""
        ;;
      linux-x86_64)
        prefix="x86_64-unknown-linux-musl"
        make_arch="x86-64"; motif="X86-64"
        drapeaux_arch="-m64"
        ;;
      linux-i686)
        prefix="i686-unknown-linux-musl"
        make_arch="x86-32"; motif="Intel 80386"
        drapeaux_arch="-m32"
        ;;
    esac
    cxx="${prefix}-g++"
    command -v "$cxx" >/dev/null 2>&1 \
      || die "$cxx introuvable dans le PATH (compilateur croise musl de nixpkgs)"
    log "cible $cible : ARCH=$make_arch, $cxx, statique musl"
    make_sf build ARCH="$make_arch" COMP=gcc CXX="$cxx" \
      EXTRACXXFLAGS="$drapeaux_arch" \
      EXTRALDFLAGS="$drapeaux_arch -static"
    strip_pour "${prefix}-strip" "$build"
    attente_machine "$build" "$motif"
    if [ "$cible" = "linux-armv7" ]; then
      abi="$(readelf -A "$build" | grep 'Tag_ABI_VFP_args' || true)"
      log "attribut ABI : ${abi:-aucun}"
      echo "$abi" | grep -q 'VFP registers' \
        || die "binaire ARMv7 non hard-float (Tag_ABI_VFP_args absent ou inattendu)"
    fi
    [ "$(readelf -d "$build" 2>/dev/null | grep -c NEEDED)" -eq 0 ] \
      || die "binaire $cible non statique (bibliotheques dynamiques requises)"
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
  android-arm64-lib|android-armv7-lib|android-x86-lib|android-x86_64-lib)
    ndk="${ANDROID_NDK_HOME:-${ANDROID_NDK_ROOT:-}}"
    [ -n "$ndk" ] || die "ANDROID_NDK_HOME ou ANDROID_NDK_ROOT non defini"
    bin="$ndk/toolchains/llvm/prebuilt/linux-x86_64/bin"
    case "$cible" in
      android-arm64-lib)
        cxx="$bin/aarch64-linux-android21-clang++"
        make_arch="general-64"; motif="AArch64"; drapeaux_arch="-m64 -DIS_64BIT" ;;
      android-armv7-lib)
        cxx="$bin/armv7a-linux-androideabi21-clang++"
        make_arch="armv7"; motif="ARM"; drapeaux_arch="-m32" ;;
      android-x86-lib)
        cxx="$bin/i686-linux-android21-clang++"
        make_arch="x86-32"; motif="Intel 80386"; drapeaux_arch="-m32 -msse2" ;;
      android-x86_64-lib)
        cxx="$bin/x86_64-linux-android21-clang++"
        make_arch="x86-64"; motif="X86-64"; drapeaux_arch="-m64 -DIS_64BIT -msse2" ;;
    esac
    [ -x "$cxx" ] || die "$cxx introuvable"
    appliquer_patch_uci
    log "cible $cible : ARCH=$make_arch, $cxx, bibliotheque partagee"
    # -static-libstdc++ : aucun libc++_shared.so a installer a cote du plugin.
    # Les cibles *-lib ne s'appuient pas sur SF11_ANDROID_STATIC (-static est
    # interdit pour un .so).
    # CXXFLAGS et LDFLAGS sont PASSES SUR LA LIGNE DE COMMANDE (et non via
    # EXTRA*) : le Makefile ajoute -fPIE/-pie des qu'OS=Android et -latomic pour
    # clang, incompatibles avec une bibliotheque partagee. Un -fPIC place avant
    # ces ajouts serait ecrase au moment de la compilation. On reprend donc les
    # seuls drapeaux utiles de Stockfish 11 (bits, prefetch, optimisations) sans
    # LTO : le LTO rejouerait lui aussi les options PIE du Makefile.
    make_sf build ARCH="$make_arch" COMP=clang CXX="$cxx" OS=Android KERNEL=OpenBSD \
      CXXFLAGS="-fPIC -std=c++11 -O3 -DNDEBUG -fno-exceptions -DNO_PREFETCH $drapeaux_arch" \
      LDFLAGS="-shared -Wl,-soname,libstockfish.so -static-libstdc++ $drapeaux_arch"
    strip_pour "$bin/llvm-strip" "$build"
    attente_machine "$build" "$motif"
    verifier_bibliotheque "$build"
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
