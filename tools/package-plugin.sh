#!/usr/bin/env bash
# Prepare un dossier de deploiement PROPRE pour le plugin boardgames, contenant
# uniquement ce dont KOReader a besoin a l'execution : code compile *.lua,
# sources *.moon et empreintes *.lua.sha256 (repli du chargeur a empreintes),
# compilateur MoonScript embarque (moonscript.lua et moonscript/), fichier
# _meta.lua, main.lua, donnees *.csv lues au runtime, moteurs Stockfish
# embarques (bin/linux-<arch>/stockfish executables statiques musl et
# bin/android-<abi>/libstockfish.so charges par dlopen), DOCUMENTATION
# DE REGLES lisible sur la liseuse, ressources eventuelles.
#
# Usage : tools/package-plugin.sh <dossier_destination>
#         tools/package-plugin.sh --zip <fichier.zip>
#
# Le mode --zip produit un paquet reproductible (ordre trie, horodatages fixes,
# entrees `boardgames.koplugin/...`) directement consommable par l'appstore.
#
# Sont EXCLUS : test/, tools/, tmp/, la DOCUMENTATION DE DEVELOPPEMENT
# (AGENTS.md, MOONSCRIPT.md a la racine ; docs/superpowers/,
# docs/deploiement.md, docs/stockfish.md, docs/formats.md), Conversation.txt,
# log, *.sdr, .git*, les sauvegardes *.sav et les reglages utilisateur
# bg_reglages_*.lua.
#
# Regle des *.md (pas de liste fichier par fichier, pour qu'une nouvelle doc de
# regles soit embarquee sans retoucher ce script) :
#   - tous les *.md de la RACINE, sauf AGENTS.md et MOONSCRIPT.md ;
#   - tous les docs/regles/*.md.
# L'arborescence relative est conservee (docs/regles/x.md reste a cet endroit
# dans le paquet). Rithmomachia.md est en plus OBLIGATOIRE : il est ouvert au
# runtime par `show_rules`, et son absence fait echouer le script (paquet
# incomplet). Tout autre sous-dossier de docs/ reste exclu.
#
# Le script imprime la liste des fichiers copies et la taille totale, puis
# verifie que tout module du plugin requis par un `require` du code embarque est
# bien present dans le paquet : il echoue sinon. Aucun acces reseau.
set -euo pipefail

# Racine du plugin : surchargee par PLUGIN_ROOT (tests), sinon le parent de
# tools/. Le script est concu pour etre lance depuis n'importe ou.
PLUGIN_ROOT="${PLUGIN_ROOT:-$(cd "$(dirname "$0")/.." && pwd)}"

log() { echo "package-plugin: $*" >&2; }
die() { echo "package-plugin: erreur: $*" >&2; exit 1; }

usage() {
  cat <<'EOF'
Usage : tools/package-plugin.sh <dossier_destination>
        tools/package-plugin.sh --zip <fichier.zip>

Prepare <dossier_destination> (recree) avec uniquement les fichiers
d'execution du plugin : *.lua de la racine (hors bg_reglages_*.lua), les
sources *.moon et leurs empreintes *.lua.sha256, moonscript.lua et moonscript/
(compilateur embarque), les donnees *.csv lues au runtime, la documentation
de regles (*.md de la racine sauf AGENTS.md et MOONSCRIPT.md, plus
docs/regles/*.md, arborescence conservee) et le dossier icons/ s'il existe.
La documentation de developpement reste exclue.

Le mode --zip construit le paquet dans un dossier temporaire, puis ecrit
<fichier.zip> avec le seul dossier racine `boardgames.koplugin/` (celui que
l'appstore attend). Les horodatages et l'ordre des entrees sont fixes : deux
executions donnent le meme sha256.

Variables : PLUGIN_ROOT (racine du plugin, defaut : parent de tools/).
EOF
}

if [ $# -eq 0 ]; then
  usage
  exit 1
fi
case "${1:-}" in
  -h|--help) usage; exit 0 ;;
esac

# Mode zip : meme contenu que le mode dossier, mais emballe sous le nom de
# dossier attendu par l'appstore. Le dossier intermediaire est toujours hors
# du plugin (le garde-fou ci-dessous refuserait une destination interieure).
ZIP=""
if [ "$1" = "--zip" ]; then
  [ $# -ge 2 ] || die "--zip attend un nom de fichier"
  ZIP="$2"
  command -v zip >/dev/null 2>&1 || die "commande zip introuvable"
  stage="$(mktemp -d)"
  trap 'rm -rf "$stage"' EXIT
  DEST="$stage/boardgames.koplugin"
else
  DEST="$1"
fi
case "$DEST" in
  ""|"/") die "destination invalide : '$DEST'" ;;
esac
[ -d "$PLUGIN_ROOT" ] || die "racine du plugin introuvable : $PLUGIN_ROOT"

# Garde-fou : ne jamais detruire la racine du plugin elle-meme ni un de ses
# sous-dossiers (evite un rm -rf recursif sur les sources).
abs_dest="$(mkdir -p "$(dirname "$DEST")" && cd "$(dirname "$DEST")" && pwd)/$(basename "$DEST")"
case "$abs_dest/" in
  "$PLUGIN_ROOT/"*) die "la destination ne doit pas etre dans le plugin ($abs_dest)" ;;
esac

rm -rf "$DEST"
mkdir -p "$DEST"

# --- Copie des fichiers d'execution -----------------------------------------

copies=0
for f in "$PLUGIN_ROOT"/*.lua; do
  [ -e "$f" ] || continue
  base="$(basename "$f")"
  case "$base" in
    bg_reglages_*.lua) continue ;;  # reglages generes par l'utilisateur
  esac
  cp -p "$f" "$DEST/"
  copies=$((copies + 1))
done

# Sources et empreintes : le chargeur recompile un .moon des qu'un .lua est
# perime ou absent, avec le compilateur embarque ci-dessous.
for f in "$PLUGIN_ROOT"/*.moon "$PLUGIN_ROOT"/*.lua.sha256; do
  [ -e "$f" ] || continue
  cp -p "$f" "$DEST/"
  copies=$((copies + 1))
done

if [ -d "$PLUGIN_ROOT/moonscript" ]; then
  cp -R "$PLUGIN_ROOT/moonscript" "$DEST/"
  copies=$((copies + 1))
fi

for f in "$PLUGIN_ROOT"/*.csv; do
  [ -e "$f" ] || continue
  cp -p "$f" "$DEST/"
  copies=$((copies + 1))
done

# Moteurs embarques : bin/linux-<arch>/stockfish (statiques musl, une arch
# par dossier) et bin/android-<abi>/libstockfish.so (dlopen). Tout autre
# fichier sous bin/ (source Stockfish, objet, temporaire) reste exclu.
if [ -d "$PLUGIN_ROOT/bin" ]; then
  while IFS= read -r -d '' f; do
    rel="${f#"$PLUGIN_ROOT"/}"
    mkdir -p "$DEST/$(dirname "$rel")"
    cp -p "$f" "$DEST/$rel"
    copies=$((copies + 1))
  done < <(find "$PLUGIN_ROOT/bin" -type f \
    \( -path '*/android-*/libstockfish.so' -o -path '*/linux-*/stockfish' \) -print0)
fi

# --- Documentation de regles (*.md) ----------------------------------------
# Regle simple et stable : *.md de la RACINE sauf les documents de developpement
# (AGENTS.md, MOONSCRIPT.md), plus docs/regles/*.md. Une nouvelle doc de regles
# est ainsi embarquee sans retoucher ce script.
DOCS_DEV_RACINE=(AGENTS.md MOONSCRIPT.md)

for f in "$PLUGIN_ROOT"/*.md; do
  [ -e "$f" ] || continue
  base="$(basename "$f")"
  exclu=0
  for dev in "${DOCS_DEV_RACINE[@]}"; do
    [ "$base" = "$dev" ] && exclu=1
  done
  [ "$exclu" -eq 1 ] && continue
  cp -p "$f" "$DEST/"
  copies=$((copies + 1))
done

# Docs de regles rangees sous docs/regles/ : arborescence relative conservee.
if [ -d "$PLUGIN_ROOT/docs/regles" ]; then
  mkdir -p "$DEST/docs/regles"
  for f in "$PLUGIN_ROOT"/docs/regles/*.md; do
    [ -e "$f" ] || continue
    cp -p "$f" "$DEST/docs/regles/"
    copies=$((copies + 1))
  done
  rmdir "$DEST/docs/regles" 2>/dev/null || true
  rmdir "$DEST/docs" 2>/dev/null || true
fi

# Fichiers de regles OBLIGATOIRES : OUVERTS AU RUNTIME par le code du plugin.
#   - Rithmomachia.md : ouvert par `show_rules` dans board_games_rithmomachia.moon
#     (ReaderUI:showReader).
# Ils sont deja copies par la regle *.md ci-dessus ; on verifie ici qu'ils
# existent (paquet incomplet sinon).
FICHIERS_REGLES=(
  Rithmomachia.md
)

for base in "${FICHIERS_REGLES[@]}"; do
  f="$PLUGIN_ROOT/$base"
  [ -f "$f" ] || die "fichier de regles lu au runtime introuvable : $f"
done

if [ -d "$PLUGIN_ROOT/icons" ]; then
  cp -R "$PLUGIN_ROOT/icons" "$DEST/"
fi

[ "$copies" -gt 0 ] || die "aucun fichier d'execution trouve sous $PLUGIN_ROOT"

# --- Verification des modules requis ----------------------------------------

# Noms (sans extension) de tous les modules du plugin : *.lua et *.moon hors
# dossiers non-executables. Un `require` dont le nom correspond a l'un d'eux
# doit trouver son .lua dans le paquet.
MODULES=()
while IFS= read -r f; do
  MODULES+=("$(basename "${f%.*}")")
done < <(find "$PLUGIN_ROOT" -type f \( -name '*.lua' -o -name '*.moon' \) \
  -not -path "$PLUGIN_ROOT/test/*" \
  -not -path "$PLUGIN_ROOT/docs/*" \
  -not -path "$PLUGIN_ROOT/tools/*" \
  -not -path "$PLUGIN_ROOT/moonscript/*" \
  -not -path "$PLUGIN_ROOT/tmp/*" 2>/dev/null || true)

est_module_plugin() {
  local n="$1" m
  for m in "${MODULES[@]}"; do
    [ "$m" = "$n" ] && return 0
  done
  return 1
}

normaliser() { # nom de module -> dernier segment (basename)
  printf '%s\n' "${1//./\/}" | awk -F/ '{print $NF}'
}

# requires <fichier> : imprime les noms cibles des require(...) trouves.
requires() {
  grep -oE "require[[:space:]]*\(?[[:space:]]*['\"][^'\"]+['\"]" "$1" 2>/dev/null \
    | sed -E "s/^[^'\"]*['\"]//; s/['\"]$//" || true
}

manquants=()
while IFS= read -r lua; do
  while IFS= read -r nom; do
    [ -n "$nom" ] || continue
    base="$(normaliser "$nom")"
    if est_module_plugin "$base"; then
      if [ ! -f "$DEST/$base.lua" ]; then
        manquants+=("$base (requis par $(basename "$lua"))")
      fi
    fi
  done < <(requires "$lua")
done < <(find "$DEST" -type f -name '*.lua' \
  -not -path "$DEST/moonscript/*")

if [ "${#manquants[@]}" -gt 0 ]; then
  log "modules requis absents du paquet :"
  for m in "${manquants[@]}"; do echo "package-plugin:   - $m" >&2; done
  die "${#manquants[@]} module(s) requis manquant(s)"
fi

# Les fichiers de regles lus au runtime doivent avoir ete copies.
for base in "${FICHIERS_REGLES[@]}"; do
  [ -f "$DEST/$base" ] || die "fichier de regles absent du paquet : $base"
done

# --- Rapport ----------------------------------------------------------------

nb_fichiers="$(find "$DEST" -type f | wc -l | tr -d ' ')"
echo "package-plugin: paquet pret dans $DEST ($nb_fichiers fichiers)"
find "$DEST" -type f -printf '%P\n' | LC_ALL=C sort
echo "package-plugin: taille totale : $(du -sh "$DEST" | cut -f1) ($(du -sb "$DEST" | cut -f1) octets)"

if [ -n "$ZIP" ]; then
  # Reproductible : meme ordre trie, memes horodatages, pas d'attributs
  # extraits de l'environnement local (-X), pas d'entrees de dossier (-D).
  mkdir -p "$(dirname "$ZIP")"
  zip_abs="$(cd "$(dirname "$ZIP")" && pwd)/$(basename "$ZIP")"
  rm -f "$zip_abs"
  (
    cd "$stage"
    find boardgames.koplugin -type f -exec touch -h -t 198001010000 {} +
    find boardgames.koplugin -type f -print | LC_ALL=C sort \
      | TZ=UTC zip -X -q -D -@ "$zip_abs"
  )
  echo "package-plugin: zip pret dans $zip_abs ($nb_fichiers fichiers, $(wc -c < "$zip_abs" | tr -d ' ') octets)"
fi
exit 0
