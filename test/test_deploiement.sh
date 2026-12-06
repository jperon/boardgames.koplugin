#!/usr/bin/env bash
# Tests HORS-LIGNE des outils de deploiement du plugin :
#   tools/package-plugin.sh  et  tools/deploy-android.sh
# Aucun appareil reel, aucun reseau : on installe un faux `adb` dans un PATH
# temporaire qui journalise ses arguments et simule les commandes de lecture.
#
# Usage : test/test_deploiement.sh     (code 0 = tout passe)
set -u

HERE="$(cd "$(dirname "$0")" && pwd)"
RACINE="$(cd "$HERE/.." && pwd)"
PACKAGE="$RACINE/tools/package-plugin.sh"
DEPLOY="$RACINE/tools/deploy-android.sh"

fails=0
pass() { echo "ok   : $*"; }
fail() { echo "FAIL : $*" >&2; fails=$((fails + 1)); }

# contient <etiquette> <sortie> <motif>
contient() {
  local etiquette="$1" sortie="$2" motif="$3"
  if printf '%s\n' "$sortie" | grep -q -- "$motif"; then
    pass "$etiquette"
  else
    fail "$etiquette : motif '$motif' absent"
    printf '%s\n' "----- sortie -----" "$sortie" "------------------" >&2
  fi
}
ne_contient_pas() {
  local etiquette="$1" sortie="$2" motif="$3"
  if printf '%s\n' "$sortie" | grep -q -- "$motif"; then
    fail "$etiquette : motif '$motif' present alors qu'il ne devrait pas"
  else
    pass "$etiquette"
  fi
}

[ -x "$PACKAGE" ] || { fail "tools/package-plugin.sh absent ou non executable"; exit 1; }

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

# ===========================================================================
# 1) Paquet : contenu attendu, exclusions respectees
# ===========================================================================

dest="$tmp/paquet"
sortie="$(bash "$PACKAGE" "$dest" 2>&1)"; rc=$?
[ "$rc" -eq 0 ] && pass "paquet : code 0" || { fail "paquet : code $rc"; echo "$sortie" >&2; }

[ -f "$dest/main.lua" ] && pass "paquet : main.lua present" || fail "paquet : main.lua absent"
[ -f "$dest/_meta.lua" ] && pass "paquet : _meta.lua present" || fail "paquet : _meta.lua absent"
[ -f "$dest/rithmomachia.csv" ] && pass "paquet : rithmomachia.csv present" || fail "paquet : rithmomachia.csv absent"
# Regles LUES A L'EXECUTION : `show_rules` ouvre Rithmomachia.md.
[ -f "$dest/Rithmomachia.md" ] && pass "paquet : Rithmomachia.md present (regles lues au runtime)" \
  || fail "paquet : Rithmomachia.md absent (show_rules ne trouvera rien)"
# Regle *.md : toute la doc de regles part sur la liseuse.
[ -f "$dest/Latrunculorum.md" ] && pass "paquet : Latrunculorum.md present (regles)" \
  || fail "paquet : Latrunculorum.md absent (regles non embarquees)"
nb_regles=0
for f in "$RACINE"/docs/regles/*.md; do
  [ -e "$f" ] || continue
  rel="docs/regles/$(basename "$f")"
  nb_regles=$((nb_regles + 1))
  [ -f "$dest/$rel" ] && pass "paquet : $rel present (arborescence conservee)" \
    || fail "paquet : $rel absent"
done
[ "$nb_regles" -gt 0 ] && pass "paquet : $nb_regles doc(s) docs/regles/*.md verifiee(s)" \
  || fail "aucun docs/regles/*.md dans le depot (test sans objet)"

nb_lua="$(find "$dest" -maxdepth 1 -name '*.lua' | wc -l | tr -d ' ')"
[ "$nb_lua" -gt 0 ] && pass "paquet : $nb_lua fichier(s) .lua inclus" || fail "paquet : aucun .lua"

# Chargeur a empreintes : sources, sidecars et compilateur embarque livres.
for f in main.lua boardgames_main.moon boardgames_main.lua.sha256 \
  zobrist.moon zobrist.lua.sha256 moonscript.lua moonscript/init.lua \
  moonscript/parse/slow.lua; do
  [ -f "$dest/$f" ] && pass "paquet : $f present (repli du chargeur)" \
    || fail "paquet : $f absent (repli du chargeur impossible)"
done
nb_moon=0
for f in "$RACINE"/*.moon; do
  [ -e "$f" ] || continue
  nb_moon=$((nb_moon + 1))
  sidecar="$(basename "$f" .moon).lua.sha256"
  [ -f "$dest/$sidecar" ] || fail "paquet : $sidecar absent"
done
[ "$nb_moon" -gt 0 ] && pass "paquet : $nb_moon source(s) .moon avec leur sidecar" \
  || fail "paquet : aucune source .moon dans le depot (test sans objet)"

# La documentation de DEVELOPPEMENT reste dehors (les sources .moon, elles,
# sont livreES pour le repli du chargeur).
for motif in 'Conversation.txt' '*.sav' '*.sdr'; do
  nb="$(find "$dest" -name "$motif" | wc -l | tr -d ' ')"
  [ "$nb" -eq 0 ] && pass "paquet : aucun $motif" || fail "paquet : $motif present ($nb)"
done
for exclu in AGENTS.md MOONSCRIPT.md docs/deploiement.md docs/stockfish.md docs/formats.md; do
  [ ! -e "$dest/$exclu" ] && pass "paquet : $exclu exclu" || fail "paquet : $exclu inclus"
done
[ ! -e "$dest/docs/superpowers" ] && pass "paquet : docs/superpowers exclu" \
  || fail "paquet : docs/superpowers inclus"
# Seul docs/regles est admis sous docs/.
nb_docs="$(find "$dest/docs" -type f ! -path "$dest/docs/regles/*" 2>/dev/null | wc -l | tr -d ' ')"
[ "$nb_docs" -eq 0 ] && pass "paquet : docs/ limite a docs/regles" \
  || fail "paquet : $nb_docs fichier(s) hors docs/regles sous docs/"
for d in test tools; do
  [ ! -e "$dest/$d" ] && pass "paquet : dossier $d exclu" || fail "paquet : dossier $d inclus"
done

# Les fichiers listes par le script existent bien.
contient "paquet : liste les fichiers" "$sortie" "main.lua"
contient "paquet : affiche la taille" "$sortie" "taille totale"

# ===========================================================================
# 2) Exclusion des reglages utilisateur et sauvegardes (arbre factice)
# ===========================================================================

faux="$tmp/fauxplugin"
mkdir -p "$faux/docs/regles"
cp "$RACINE/main.lua" "$RACINE/_meta.lua" "$faux/"
cp "$RACINE/rithmomachia.csv" "$RACINE/Rithmomachia.md" "$faux/"
printf 'return {}\n' > "$faux/bg_reglages_joueur.lua"
printf 'x\n' > "$faux/partie.sav"
printf 'regles maison\n' > "$faux/Latrunculorum.md"
printf 'developpement\n' > "$faux/AGENTS.md"
printf 'developpement\n' > "$faux/MOONSCRIPT.md"
printf 'reference\n' > "$faux/docs/regles/ref.md"
printf 'developpement\n' > "$faux/docs/deploiement.md"
mkdir -p "$faux/bin/android-arm64-v8a" "$faux/bin/android-armeabi-v7a" \
  "$faux/bin/android-x86" "$faux/bin/android-x86_64" "$faux/bin/linux-armv7"
for abi in android-arm64-v8a android-armeabi-v7a android-x86 android-x86_64; do
  printf ' bibliotheque Android %s\n' "$abi" > "$faux/bin/$abi/libstockfish.so"
done
printf ' executable musl\n' > "$faux/bin/linux-armv7/stockfish"
printf ' source Stockfish (doit rester dehors)\n' > "$faux/bin/sources.tar.gz"
sortie="$(PLUGIN_ROOT="$faux" bash "$PACKAGE" "$tmp/paquet-faux" 2>&1)"; rc=$?
[ "$rc" -eq 0 ] && pass "paquet factice : code 0" || { fail "paquet factice : code $rc"; echo "$sortie" >&2; }
[ -e "$tmp/paquet-faux/bg_reglages_joueur.lua" ] && fail "paquet : bg_reglages_*.lua devrait etre exclu" \
  || pass "paquet : bg_reglages_*.lua exclu"
[ -e "$tmp/paquet-faux/partie.sav" ] && fail "paquet : *.sav devrait etre exclu" \
  || pass "paquet : *.sav exclu"
[ -e "$tmp/paquet-faux/Rithmomachia.md" ] && pass "paquet factice : Rithmomachia.md copie" \
  || fail "paquet factice : Rithmomachia.md absent"
# Regle *.md : les docs de regles de la racine et docs/regles/ passent...
[ -e "$tmp/paquet-faux/Latrunculorum.md" ] && pass "paquet factice : *.md de racine (Latrunculorum.md) copie" \
  || fail "paquet factice : Latrunculorum.md absent"
[ -e "$tmp/paquet-faux/docs/regles/ref.md" ] && pass "paquet factice : docs/regles/*.md copie (arborescence)" \
  || fail "paquet factice : docs/regles/ref.md absent"
[ -e "$tmp/paquet-faux/bin/android-arm64-v8a/libstockfish.so" ] \
  && pass "paquet factice : bin/android-<abi>/libstockfish.so copie" \
  || fail "paquet factice : libstockfish.so absent (dlopen Android impossible)"
[ -e "$tmp/paquet-faux/bin/linux-armv7/stockfish" ] \
  && pass "paquet factice : bin/linux-<arch>/stockfish copie" \
  || fail "paquet factice : executable Linux absent"
[ ! -e "$tmp/paquet-faux/bin/sources.tar.gz" ] \
  && pass "paquet factice : sources Stockfish exclues" \
  || fail "paquet factice : sources Stockfish embarquees"
# ... la documentation de developpement non.
for exclu in AGENTS.md MOONSCRIPT.md docs/deploiement.md; do
  [ -e "$tmp/paquet-faux/$exclu" ] && fail "paquet : $exclu devrait etre exclu" \
    || pass "paquet : $exclu exclu"
done

# ... et un fichier de regles lu au runtime manquant fait echouer le paquet.
faux_sans_regles="$tmp/fauxplugin-sans-regles"
mkdir -p "$faux_sans_regles"
cp "$RACINE/main.lua" "$RACINE/_meta.lua" "$faux_sans_regles/"
sortie="$(PLUGIN_ROOT="$faux_sans_regles" bash "$PACKAGE" "$tmp/paquet-sans-regles" 2>&1)"; rc=$?
[ "$rc" -ne 0 ] && pass "regles manquantes : code non nul" || fail "regles manquantes : code 0 inattendu"
contient "regles manquantes : signale Rithmomachia.md" "$sortie" "Rithmomachia.md"

# ===========================================================================
# 2b) Mode --zip : racine attendue par l'appstore, reproductible
# ===========================================================================

if command -v zip >/dev/null 2>&1 && command -v unzip >/dev/null 2>&1; then
  sortie="$(PLUGIN_ROOT="$faux" bash "$PACKAGE" --zip "$tmp/paquet1.zip" 2>&1)"; rc=$?
  [ "$rc" -eq 0 ] && pass "zip : code 0" || { fail "zip : code $rc"; echo "$sortie" >&2; }
  noms="$(unzip -Z1 "$tmp/paquet1.zip" 2>/dev/null)"
  contient "zip : dossier racine boardgames.koplugin" "$noms" "^boardgames.koplugin/_meta.lua$"
  for entree in main.lua bin/linux-armv7/stockfish \
    bin/android-arm64-v8a/libstockfish.so bin/android-armeabi-v7a/libstockfish.so \
    bin/android-x86/libstockfish.so bin/android-x86_64/libstockfish.so; do
    contient "zip : $entree present" "$noms" "^boardgames.koplugin/$entree\$"
  done
  if printf '%s\n' "$noms" | grep -qE '(^|/)(test|tools|tmp|\.git)/|sources\.tar\.gz'; then
    fail "zip : developpement/sources Stockfish present(s)"
  else
    pass "zip : ni test/, tools/, tmp/, .git/ ni sources Stockfish"
  fi
  sortie="$(PLUGIN_ROOT="$faux" bash "$PACKAGE" --zip "$tmp/paquet2.zip" 2>&1)"; rc=$?
  [ "$rc" -eq 0 ] && pass "zip bis : code 0" || fail "zip bis : code $rc"
  sha1="$(sha256sum "$tmp/paquet1.zip" | cut -d' ' -f1)"
  sha2="$(sha256sum "$tmp/paquet2.zip" | cut -d' ' -f1)"
  [ "$sha1" = "$sha2" ] && pass "zip reproductible ($sha1)" \
    || fail "zip non reproductible : $sha1 != $sha2"
else
  echo "zip/unzip absents : test du mode --zip saute"
fi

# ===========================================================================
# 2c) Version de _meta coherente avec le contrat de tag du workflow
# ===========================================================================

version_moon="$(sed -nE 's/^[[:space:]]*version:[[:space:]]*"([^"]+)".*/\1/p' "$RACINE/_meta.moon")"
version_lua="$(sed -nE 's/^[[:space:]]*version[[:space:]]*=[[:space:]]*"([^"]+)".*/\1/p' "$RACINE/_meta.lua")"
[ -n "$version_moon" ] && [ "$version_moon" = "$version_lua" ] \
  && pass "version _meta.moon/_meta.lua coherente ($version_moon)" \
  || fail "version incoherente : $version_moon != $version_lua"

# ===========================================================================
# 3) Echec si un module requis manque
# ===========================================================================

copie="$tmp/plugin-incomplet"
cp -R "$RACINE" "$copie"
rm -rf "$copie/.git" "$copie/test" "$copie/docs" "$copie/tools"
# zobrist.lua requis par ai_*.lua ; on garde zobrist.moon (le module est connu)
# mais on retire le .lua : le paquet doit echouer.
rm -f "$copie/zobrist.lua"
[ -f "$copie/zobrist.moon" ] || fail "preparation : zobrist.moon absent de la copie"
sortie="$(PLUGIN_ROOT="$copie" bash "$PACKAGE" "$tmp/paquet-incomplet" 2>&1)"; rc=$?
[ "$rc" -ne 0 ] && pass "module manquant : code non nul" || fail "module manquant : code 0 inattendu"
contient "module manquant : signale zobrist" "$sortie" "zobrist"

# ===========================================================================
# 4) Sans -s : deploy-android refuse
# ===========================================================================

if [ -x "$DEPLOY" ]; then
  sortie="$(bash "$DEPLOY" 2>&1)"; rc=$?
  [ "$rc" -ne 0 ] && pass "sans -s : code non nul" || fail "sans -s : code 0 inattendu"
  contient "sans -s : refuse (serie obligatoire)" "$sortie" "obligatoire"

  # =======================================================================
  # 5) Mode simulation : seules des commandes de LECTURE atteignent adb
  # =======================================================================
  bin="$tmp/bin"; mkdir -p "$bin"
  cat > "$bin/adb" <<'FAKEADB'
#!/usr/bin/env bash
printf '%s\n' "$*" >> "$FAKE_LOG"
DEST="${FAKE_DEST:-/sdcard/koreader/plugins/boardgames.koplugin}"
case "$*" in
  *get-state*) echo device; exit 0 ;;
  *ro.product.model*) echo FakeDevice; exit 0 ;;
esac
case "$*" in
  *"shell find"*)
    # Simule `find <dest> -type f` : chemins ABSOLUS et fins de ligne CRLF
    # comme adb. FAKE_SANS_FIND = appareil sans find ; FAKE_MANQUE = un
    # fichier present en local mais oublie a distance.
    [ -z "${FAKE_SANS_FIND:-}" ] || { echo "find: not found" >&2; exit 127; }
    ( cd "$FAKE_PAQUET" && find . -type f -print | sed 's|^\./||' | LC_ALL=C sort ) \
      | if [ -z "${FAKE_MANQUE:-}" ]; then cat; else grep -vxF "$FAKE_MANQUE" || true; fi \
      | while IFS= read -r rel; do printf '%s/%s\r\n' "$DEST" "$rel"; done
    exit 0 ;;
  *"shell ls -1p"*)
    # Simule `ls -1p <dir>` : les sous-dossiers finissent par « / ».
    args="$*"
    dir="${args##*ls -1p }"
    rel="${dir#"$DEST"}"; rel="${rel#/}"
    src="$FAKE_PAQUET${rel:+/$rel}"
    ( cd "$src" 2>/dev/null && ls -1p ) | sed 's/$/\r/'
    exit 0 ;;
esac
exit 0
FAKEADB
  chmod +x "$bin/adb"

  paquet_deploy="$tmp/paquet-deploy"
  bash "$PACKAGE" "$paquet_deploy" >/dev/null 2>&1

  export FAKE_LOG="$tmp/adb-sim.log"; : > "$FAKE_LOG"
  export FAKE_PAQUET="$paquet_deploy"
  sortie="$(PATH="$bin:$PATH" bash "$DEPLOY" -s SERIE-SIM --paquet "$paquet_deploy" 2>&1)"; rc=$?
  [ "$rc" -eq 0 ] && pass "simulation : code 0" || { fail "simulation : code $rc"; echo "$sortie" >&2; }

  # Le faux adb ne doit avoir recu que des commandes de lecture.
  if grep -qE '(push|shell rm |shell mkdir|install)' "$FAKE_LOG"; then
    fail "simulation : commande de modification envoyee a adb"
    cat "$FAKE_LOG" >&2
  else
    pass "simulation : aucune commande de modification envoyee a adb"
  fi
  # ... mais les lectures de verification ont bien eu lieu.
  contient "simulation : get-state effectue" "$(cat "$FAKE_LOG")" "get-state"
  contient "simulation : modele affiche" "$sortie" "FakeDevice"
  # Les commandes simulees sont affichees avec le bon appareil.
  contient "simulation : affiche le push prevu" "$sortie" "push"

  # =======================================================================
  # 6) Mode reel : sequence exacte, toujours le bon -s
  # =======================================================================
  export FAKE_LOG="$tmp/adb-reel.log"; : > "$FAKE_LOG"
  sortie="$(PATH="$bin:$PATH" bash "$DEPLOY" -s SERIE-REEL --oui --paquet "$paquet_deploy" 2>&1)"; rc=$?
  [ "$rc" -eq 0 ] && pass "reel : code 0" || { fail "reel : code $rc"; echo "$sortie" >&2; }

  log="$(cat "$FAKE_LOG")"
  contient "reel : get-state" "$log" "^-s SERIE-REEL get-state$"
  contient "reel : getprop modele" "$log" "getprop ro.product.model"
  contient "reel : rm du dossier du plugin" "$log" "shell rm -rf -- /sdcard/koreader/plugins/boardgames.koplugin"
  contient "reel : mkdir du dossier" "$log" "shell mkdir -p -- /sdcard/koreader/plugins/boardgames.koplugin"
  contient "reel : push du paquet" "$log" "push .* /sdcard/koreader/plugins/boardgames.koplugin/"
  contient "reel : liste recursive distante" "$log" "shell find /sdcard/koreader/plugins/boardgames.koplugin -type f"

  # Le paquet contient un SOUS-DOSSIER (docs/regles) : la verification doit le
  # compter recursivement, sans fausse alerte.
  nb_paquet="$(find "$paquet_deploy" -type f | wc -l | tr -d ' ')"
  nb_imbriques="$(find "$paquet_deploy" -mindepth 2 -type f | wc -l | tr -d ' ')"
  [ "$nb_imbriques" -gt 0 ] && pass "reel : paquet avec $nb_imbriques fichier(s) en sous-dossier" \
    || fail "reel : paquet sans fichier en sous-dossier (test sans objet)"
  ne_contient_pas "reel : pas de fausse incoherence (sous-dossier compte)" "$sortie" "incoherence"
  contient "reel : compte recursif identique au local" "$sortie" "fichiers pousses : $nb_paquet, listes a distance : $nb_paquet"
  contient "reel : deploiement termine" "$sortie" "deploiement termine : $nb_paquet fichiers"

  # Aucun appel adb ne doit viser un autre appareil.
  if grep -v '^-s SERIE-REEL ' "$FAKE_LOG" | grep -q .; then
    fail "reel : un appel adb ne cible pas SERIE-REEL"
    cat "$FAKE_LOG" >&2
  else
    pass "reel : tous les appels adb portent -s SERIE-REEL"
  fi
  # Aucune sauvegarde / reglage n'est touche.
  ne_contient_pas "reel : ne touche pas aux *.sav" "$log" "\.sav"
  ne_contient_pas "reel : n'efface pas le dossier koreader" "$log" "rm -rf -- /sdcard/koreader$"

  # =======================================================================
  # 7) Ecart REEL : un fichier manque a distance -> echec explicite
  # =======================================================================
  manquant="docs/regles/$(cd "$paquet_deploy/docs/regles" && ls -1 | head -1)"
  [ -n "$manquant" ] && pass "ecart : temoin choisi ($manquant)" \
    || fail "ecart : aucun fichier docs/regles pour le temoin"
  export FAKE_LOG="$tmp/adb-ecart.log"; : > "$FAKE_LOG"
  sortie="$(FAKE_MANQUE="$manquant" PATH="$bin:$PATH" bash "$DEPLOY" -s SERIE-REEL --oui --paquet "$paquet_deploy" 2>&1)"; rc=$?
  [ "$rc" -ne 0 ] && pass "ecart : code non nul" || fail "ecart : code 0 inattendu"
  contient "ecart : incoherence signalee" "$sortie" "incoherence"
  contient "ecart : fichier absent nomme" "$sortie" "absent a distance : $manquant"

  # =======================================================================
  # 8) Repli : appareil sans `find` -> parcours ls -1p recursif, toujours vert
  # =======================================================================
  export FAKE_LOG="$tmp/adb-repli.log"; : > "$FAKE_LOG"
  sortie="$(FAKE_SANS_FIND=1 PATH="$bin:$PATH" bash "$DEPLOY" -s SERIE-REEL --oui --paquet "$paquet_deploy" 2>&1)"; rc=$?
  [ "$rc" -eq 0 ] && pass "repli sans find : code 0" || { fail "repli sans find : code $rc"; echo "$sortie" >&2; }
  contient "repli sans find : signale le repli" "$sortie" "repli sur un parcours ls -1p recursif"
  contient "repli sans find : ls -1p utilise" "$(cat "$FAKE_LOG")" "shell ls -1p /sdcard/koreader/plugins/boardgames.koplugin"
  contient "repli sans find : sous-dossier parcouru" "$(cat "$FAKE_LOG")" "shell ls -1p /sdcard/koreader/plugins/boardgames.koplugin/docs/regles"
  contient "repli sans find : deploiement termine" "$sortie" "deploiement termine : $nb_paquet fichiers"
else
  fail "tools/deploy-android.sh absent ou non executable"
fi

if [ "$fails" -eq 0 ]; then
  echo "== test_deploiement : tout passe"
  exit 0
fi
echo "== test_deploiement : $fails echec(s)" >&2
exit 1
