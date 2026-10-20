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

# Les sources et la documentation de DEVELOPPEMENT restent dehors.
for motif in '*.moon' 'Conversation.txt' '*.sav' '*.sdr'; do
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
case "$*" in
  *get-state*) echo device ;;
  *ro.product.model*) echo FakeDevice ;;
  *"ls -1"*)
    # Simule le listing distant : autant de lignes que de fichiers du paquet.
    n="$(find "$FAKE_PAQUET" -type f | wc -l | tr -d ' ')"
    i=1; while [ "$i" -le "$n" ]; do echo "fichier-$i.lua"; i=$((i + 1)); done
    ;;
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
  contient "reel : ls distant" "$log" "shell ls -1 /sdcard/koreader/plugins/boardgames.koplugin"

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
else
  fail "tools/deploy-android.sh absent ou non executable"
fi

if [ "$fails" -eq 0 ]; then
  echo "== test_deploiement : tout passe"
  exit 0
fi
echo "== test_deploiement : $fails echec(s)" >&2
exit 1
