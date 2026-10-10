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
  if echo "$sortie" | grep -q "$motif"; then
    pass "$etiquette"
  else
    fail "$etiquette : motif '$motif' absent"
    printf '%s\n' "----- sortie -----" "$sortie" "------------------" >&2
  fi
}

# ne_contient_pas <etiquette> <sortie> <motif>
ne_contient_pas() {
  etiquette="$1"; sortie="$2"; motif="$3"
  if echo "$sortie" | grep -q "$motif"; then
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
for c in native kobo android-arm64 android-armv7 generique; do
  contient "--help mentionne $c" "$sortie" "$c"
done

# 3) Cible inconnue : refusee, code non nul.
sortie="$(bash "$SCRIPT" gameduino 2>&1)"; rc=$?
[ "$rc" -ne 0 ] && pass "cible inconnue : code non nul" \
  || fail "cible inconnue : code 0 inattendu"
contient "cible inconnue refusee" "$sortie" "cible inconnue"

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
for c in native kobo android-arm64 android-armv7 generique; do
  sortie="$(SF11_TARBALL="$faux" bash "$SCRIPT" "$c" "$tmp/out-$c" 2>&1)"
  ne_contient_pas "cible $c non refusee comme inconnue" "$sortie" "cible inconnue"
  contient "cible $c reconnue (sha256)" "$sortie" "sha256 invalide"
done

if [ "$fails" -eq 0 ]; then
  echo "== test_build_stockfish11 : tout passe"
  exit 0
fi
echo "== test_build_stockfish11 : $fails echec(s)" >&2
exit 1
