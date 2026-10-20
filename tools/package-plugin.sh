#!/usr/bin/env bash
# Prepare un dossier de deploiement PROPRE pour le plugin boardgames, contenant
# uniquement ce dont KOReader a besoin a l'execution (code compile *.lua, fichier
# _meta.lua, main.lua, donnees *.csv lues au runtime, fichiers de regles *.md
# OUVERTS au runtime, ressources eventuelles).
#
# Usage : tools/package-plugin.sh <dossier_destination>
#
# Sont EXCLUS : test/, docs/, tools/, les sources *.moon, la DOCUMENTATION *.md
# (MOONSCRIPT.md, AGENTS.md, Latrunculorum.md, docs/**), Conversation.txt, log,
# *.sdr, .git*, tests/, les sauvegardes *.sav et les reglages utilisateur
# bg_reglages_*.lua.
#
# Regle des *.md : un fichier de regles n'est copie que s'il est LU A
# L'EXECUTION par le code du plugin (aujourd'hui Rithmomachia.md, ouvert par
# `show_rules`). La liste est explicite (FICHIERS_REGLES) : ne jamais elargir a
# `*.md`, sinon la documentation partirait dans le paquet. Un fichier de cette
# liste absent de la racine du plugin fait echouer le script (paquet incomplet).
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

Prepare <dossier_destination> (recree) avec uniquement les fichiers
d'execution du plugin : *.lua de la racine (hors bg_reglages_*.lua), les
donnees *.csv lues au runtime, les fichiers de regles *.md lus au runtime
(liste explicite FICHIERS_REGLES ; la documentation *.md reste exclue) et le
dossier icons/ s'il existe.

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

DEST="$1"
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

for f in "$PLUGIN_ROOT"/*.csv; do
  [ -e "$f" ] || continue
  cp -p "$f" "$DEST/"
  copies=$((copies + 1))
done

# Fichiers de regles OUVERTS AU RUNTIME par le code du plugin. Liste explicite :
#   - Rithmomachia.md : ouvert par `show_rules` dans board_games_rithmomachia.moon
#     (ReaderUI:showReader).
# Volontairement ABSENTS : AGENTS.md, MOONSCRIPT.md, Latrunculorum.md (jamais lu
# a l'execution : bg_regles.moon fournit le texte des regles) et docs/**.md.
FICHIERS_REGLES=(
  Rithmomachia.md
)

for base in "${FICHIERS_REGLES[@]}"; do
  f="$PLUGIN_ROOT/$base"
  [ -f "$f" ] || die "fichier de regles lu au runtime introuvable : $f"
  cp -p "$f" "$DEST/"
  copies=$((copies + 1))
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
  -not -path "$PLUGIN_ROOT/tools/*" 2>/dev/null || true)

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
done < <(find "$DEST" -type f -name '*.lua')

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
exit 0
