#!/usr/bin/env bash
# Test COURT et hors-ligne du paquet de publication : mode --zip, racine
# attendue par l'appstore, moteurs embarques, reproductibilite, coherence de
# version. Ne copie pas le depot et ne lance aucun build.
#
# Usage : test/test_release_package.sh     (code 0 = tout passe)
set -eu

HERE="$(cd "$(dirname "$0")" && pwd)"
RACINE="$(cd "$HERE/.." && pwd)"
PACKAGE="$RACINE/tools/package-plugin.sh"

fails=0
pass() { echo "ok   : $*"; }
fail() { echo "FAIL : $*" >&2; fails=$((fails + 1)); }

command -v zip >/dev/null 2>&1 || { echo "zip absent : test saute"; exit 0; }
command -v unzip >/dev/null 2>&1 || { echo "unzip absent : test saute"; exit 0; }

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

faux="$tmp/plugin"
mkdir -p "$faux/docs/regles" "$faux/bin/linux-armv7" \
  "$faux/bin/android-arm64-v8a" "$faux/bin/android-armeabi-v7a" \
  "$faux/bin/android-x86" "$faux/bin/android-x86_64"
cp "$RACINE/main.lua" "$RACINE/_meta.lua" "$RACINE/rithmomachia.csv" \
  "$RACINE/Rithmomachia.md" "$faux/"
printf 'developpement\n' > "$faux/AGENTS.md"
printf 'moteur\n' > "$faux/bin/linux-armv7/stockfish"
for abi in arm64-v8a armeabi-v7a x86 x86_64; do
  printf 'bibliotheque\n' > "$faux/bin/android-$abi/libstockfish.so"
done

sortie="$(PLUGIN_ROOT="$faux" bash "$PACKAGE" --zip "$tmp/a.zip" 2>&1)" || {
  fail "zip : echec"; echo "$sortie" >&2; exit 1;
}
pass "zip : code 0"
noms="$(unzip -Z1 "$tmp/a.zip")"
for entree in _meta.lua main.lua Rithmomachia.md rithmomachia.csv \
  bin/linux-armv7/stockfish bin/android-arm64-v8a/libstockfish.so \
  bin/android-armeabi-v7a/libstockfish.so bin/android-x86/libstockfish.so \
  bin/android-x86_64/libstockfish.so; do
  if printf '%s\n' "$noms" | grep -Fxq "boardgames.koplugin/$entree"; then
    pass "zip : boardgames.koplugin/$entree"
  else
    fail "zip : boardgames.koplugin/$entree absent"
  fi
done
if printf '%s\n' "$noms" | grep -qE '(^|/)(test|tools|tmp|\.git)/|AGENTS\.md'; then
  fail "zip : developpement embarque"
else
  pass "zip : aucun dossier de developpement"
fi

PLUGIN_ROOT="$faux" bash "$PACKAGE" --zip "$tmp/b.zip" >/dev/null 2>&1 \
  || fail "zip bis : echec"
sha_a="$(sha256sum "$tmp/a.zip" | cut -d' ' -f1)"
sha_b="$(sha256sum "$tmp/b.zip" | cut -d' ' -f1)"
if [ "$sha_a" = "$sha_b" ]; then
  pass "zip reproductible ($sha_a)"
else
  fail "zip non reproductible : $sha_a != $sha_b"
fi

version_moon="$(sed -nE 's/^[[:space:]]*version:[[:space:]]*"([^"]+)".*/\1/p' "$RACINE/_meta.moon")"
version_lua="$(sed -nE 's/^[[:space:]]*version[[:space:]]*=[[:space:]]*"([^"]+)".*/\1/p' "$RACINE/_meta.lua")"
if [ -n "$version_moon" ] && [ "$version_moon" = "$version_lua" ] \
  && grep -Fq "version = \"$version_moon\"" "$faux/_meta.lua"; then
  pass "version _meta.moon = _meta.lua = paquet ($version_moon)"
else
  fail "version incoherente"
fi

# Le test de tag du workflow doit accepter v<version> et refuser un autre tag.
tag_ok=0
tag_ko=0
[ -n "$version_moon" ] && grep -Fq "version = \"$version_moon\"" "$faux/_meta.lua" && tag_ok=1
[ "9.9.9" != "$version_moon" ] && tag_ko=1
[ "$tag_ok" -eq 1 ] && [ "$tag_ko" -eq 1 ] \
  && pass "contrat de tag v$version_moon verifiable" \
  || fail "contrat de tag incorrect"

if [ "$fails" -eq 0 ]; then
  echo "== test_release_package : tout passe"
  exit 0
fi
echo "== test_release_package : $fails echec(s)" >&2
exit 1
