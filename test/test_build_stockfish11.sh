#!/usr/bin/env bash
# Tests HORS-LIGNE de tools/build-stockfish11.sh : aucune compilation, aucun
# reseau. On verifie l'interface (aide, cibles) et la verification sha256 en
# fournissant une archive factice via SF11_TARBALL.
#
# Usage : test/test_build_stockfish11.sh     (code 0 = tout passe)
set -u

HERE="$(cd "$(dirname "$0")" && pwd)"
SCRIPT="$HERE/../tools/build-stockfish11.sh"

fails=0
pass() { echo "ok   : $*"; }
fail() { echo "FAIL : $*" >&2; fails=$((fails + 1)); }

# contient <etiquette> <sortie> <motif>
contient() {
  etiquette="$1"; sortie="$2"; motif="$3"
  if echo "$sortie" | grep -q -- "$motif"; then
    pass "$etiquette"
  else
    fail "$etiquette : motif '$motif' absent"
    printf '%s\n' "----- sortie -----" "$sortie" "------------------" >&2
  fi
}

# ne_contient_pas <etiquette> <sortie> <motif>
ne_contient_pas() {
  etiquette="$1"; sortie="$2"; motif="$3"
  if echo "$sortie" | grep -q -- "$motif"; then
    fail "$etiquette : motif '$motif' present alors qu'il ne devrait pas"
  else
    pass "$etiquette"
  fi
}

[ -x "$SCRIPT" ] || { fail "tools/build-stockfish11.sh absent ou non executable"; exit 1; }

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

# 1) Sans argument : aide affichee, code non nul.
sortie="$(bash "$SCRIPT" 2>&1)"; rc=$?
[ "$rc" -ne 0 ] && pass "sans argument : code non nul" \
  || fail "sans argument : code 0 inattendu"
contient "sans argument : aide affichee" "$sortie" "Usage"

# 2) --help : code 0, les cibles documentees y figurent.
sortie="$(bash "$SCRIPT" --help 2>&1)"; rc=$?
[ "$rc" -eq 0 ] && pass "--help : code 0" || fail "--help : code $rc"
for c in native linux-armv7 linux-aarch64 linux-x86_64 linux-i686 android-arm64 android-armv7 android-arm64-lib android-armv7-lib android-x86-lib android-x86_64-lib generique; do
  contient "--help mentionne $c" "$sortie" "$c"
done

# 3) Cible inconnue : refusee, code non nul.
sortie="$(bash "$SCRIPT" gameduino 2>&1)"; rc=$?
[ "$rc" -ne 0 ] && pass "cible inconnue : code non nul" \
  || fail "cible inconnue : code 0 inattendu"
contient "cible inconnue refusee" "$sortie" "cible inconnue"

# 3b) L'ancienne cible kobo a ete REMPLACEE par linux-armv7 : aucun doublon.
sortie="$(bash "$SCRIPT" kobo 2>&1)"; rc=$?
[ "$rc" -ne 0 ] && pass "cible kobo retiree : code non nul" \
  || fail "cible kobo encore acceptee (code 0)"
contient "cible kobo refusee (plus de doublon legacy)" "$sortie" "cible inconnue"

# 4) Archive alteree : sha256 refuse, aucune destination produite.
faux="$tmp/faux.tar.gz"
printf 'ceci n est pas stockfish' | gzip >"$faux"
sortie="$(SF11_TARBALL="$faux" bash "$SCRIPT" native "$tmp/out" 2>&1)"; rc=$?
[ "$rc" -ne 0 ] && pass "archive alteree : code non nul" \
  || fail "archive alteree : code 0 inattendu"
contient "sha256 refuse une archive alteree" "$sortie" "sha256 invalide"
if [ -e "$tmp/out" ]; then fail "archive alteree : une destination a ete creee"
else pass "archive alteree : aucune destination produite"; fi

# 5) Chaque cible documentee est reconnue : avec une archive alteree elle
#    echoue sur le sha256 (et jamais sur 'cible inconnue').
for c in native linux-armv7 linux-aarch64 linux-x86_64 linux-i686 android-arm64 android-armv7 android-arm64-lib android-armv7-lib android-x86-lib android-x86_64-lib generique; do
  sortie="$(SF11_TARBALL="$faux" bash "$SCRIPT" "$c" "$tmp/out-$c" 2>&1)"
  ne_contient_pas "cible $c non refusee comme inconnue" "$sortie" "cible inconnue"
  contient "cible $c reconnue (sha256)" "$sortie" "sha256 invalide"
done

# 6) SF11_TEST_BINAIRE : pose de la destination sans compilation. On simule
#    l'absence de la commande `file` (PATH restreint, sans `file`) : le script
#    doit continuer et sortir en 0 (l'ancien comportement etait
#    « file: commande introuvable », code de sortie non nul).
elf="$(command -v true 2>/dev/null || true)"
[ -f "$elf" ] || elf=/bin/sh
if [ -f "$elf" ]; then
  fake="$tmp/fakebin"
  mkdir -p "$fake"
  for c in dirname mkdir cp chmod wc tr readelf awk; do
    ln -sf "$(command -v "$c")" "$fake/$c" 2>/dev/null || true
  done
  bashabs="$(command -v bash)"
  if [ -e "$fake/file" ]; then fail "fakebin contient 'file' : simulation invalide"
  else pass "fakebin sans 'file' (absence simulee)"; fi

  sortie="$(SF11_TEST_BINAIRE="$elf" PATH="$fake" "$bashabs" "$SCRIPT" native "$tmp/dest-nofile" 2>&1)"; rc=$?
  [ "$rc" -eq 0 ] && pass "file absent : code 0" || fail "file absent : code $rc"
  contient "file absent : branche signalee" "$sortie" "file.*absente"
  ne_contient_pas "file absent : aucune « commande introuvable » (en)" "$sortie" "command not found"
  if [ -x "$tmp/dest-nofile" ]; then pass "file absent : destination posee et executable"
  else fail "file absent : destination absente"; fi

  # Controle positif : `file` disponible, il est appele, code toujours 0.
  sortie="$(SF11_TEST_BINAIRE="$elf" bash "$SCRIPT" native "$tmp/dest-withfile" 2>&1)"; rc=$?
  [ "$rc" -eq 0 ] && pass "file present : code 0" || fail "file present : code $rc"
  if [ -x "$tmp/dest-withfile" ]; then pass "file present : destination posee"
  else fail "file present : destination absente"; fi

  # Un binaire absent est refuse (garde-fou de poser_destination).
  sortie="$(SF11_TEST_BINAIRE="$tmp/inexistant" bash "$SCRIPT" native "$tmp/dest-absent" 2>&1)"; rc=$?
  [ "$rc" -ne 0 ] && pass "binaire de test absent : code non nul" \
    || fail "binaire de test absent : code 0 inattendu"
else
  fail "aucun ELF de reference (true/sh) pour tester SF11_TEST_BINAIRE"
fi

# 7) Chaine de build retenue : zig (cache Nix) et NDK stable, pas de cross-gcc
#    recompile et pas de preversion rc.
ALL="$HERE/../tools/build-all.sh"
if grep -q -- '-p zig' "$ALL"; then pass "build-all utilise zig (cache Nix)"
else fail "build-all n'utilise pas zig"; fi
if grep -q 'composeAndroidPackages' "$ALL"; then pass "build-all utilise le NDK stable composeAndroidPackages"
else fail "build-all n'utilise pas le NDK stable"; fi
if grep -E '^[^#]*(pkgsCross|ndk-bundle\.v[0-9].*rc)' "$ALL" | grep -q .; then
  fail "build-all contient encore cross-gcc ou un NDK rc"
else
  pass "build-all : ni cross-gcc ni NDK rc"
fi

# 8) Cible linux-armv7 portable : l'aide et le script ne doivent plus proposer
#    cortex_a7 (VFPv4 + NEON FMA + idiv -> SIGILL sur Cortex-A8/i.MX50), mais
#    ARMv7-A + VFPv3-D16 sans NEON, avec des garde-fous sur readelf -A.
sortie="$(bash "$SCRIPT" --help 2>&1)"
contient "--help : cible ARMv7-A VFPv3-D16 sans NEON" "$sortie" "generic+v7a+vfp3d16-neon"
contient "--help : compatibilite Cortex-A8 documentee" "$sortie" "Cortex-A8"
ne_contient_pas "--help : plus de cortex_a7" "$sortie" "cortex_a7"

script_contenu="$(cat "$SCRIPT")"
contient "script : -mcpu=generic+v7a+vfp3d16-neon" "$script_contenu" "-mcpu=generic+v7a+vfp3d16-neon"
ne_contient_pas "script : plus de -mcpu=cortex_a7" "$script_contenu" "-mcpu=cortex_a7"
contient "script : refus du FMA VFPv4" "$script_contenu" "Fused-MAC"
contient "script : refus du NEON obligatoire" "$script_contenu" "Tag_Advanced_SIMD_arch: NEON"
contient "script : refus de l'idiv" "$script_contenu" "Tag_DIV_use: Allowed"
contient "script : exigence VFPv3" "$script_contenu" "Tag_FP_arch: VFPv3"

DOC="$HERE/../docs/stockfish.md"
contient "docs : cible ARMv7 portable documentee" "$(cat "$DOC")" "vfp3d16-neon"

if [ "$fails" -eq 0 ]; then
  echo "== test_build_stockfish11 : tout passe"
  exit 0
fi
echo "== test_build_stockfish11 : $fails echec(s)" >&2
exit 1
