#!/usr/bin/env bash
# Deploie le paquet du plugin boardgames sur UN appareil Android via adb.
#
# SECURITE :
#   * -s <serie> est OBLIGATOIRE (numero de serie adb ou ip:port) : aucune
#     valeur par defaut, le script refuse de continuer sans.
#   * mode SIMULATION par defaut : les commandes adb de modification sont
#     affichees, jamais executees. Elles ne sont lancees qu'avec --oui.
#   * avant d'agir, l'appareil est interroge (get-state, getprop) pour que
#     l'operateur confirme le bon modele.
#   * seul le dossier /sdcard/koreader/plugins/boardgames.koplugin est supprime
#     puis remplace. Les sauvegardes (*.sav) et reglages de KOReader ne sont
#     jamais touches.
#
# Usage :
#   tools/deploy-android.sh -s <serie> [--oui] [--paquet <dir>] [--distant <dir>]
#   tools/deploy-android.sh --help
set -euo pipefail

SERIE=""
EXECUTER=0
PAQUET=""
DEST="/sdcard/koreader/plugins/boardgames.koplugin"

HERE="$(cd "$(dirname "$0")" && pwd)"

log() { echo "deploy-android: $*" >&2; }
die() { echo "deploy-android: erreur: $*" >&2; exit 1; }

usage() {
  cat <<'EOF'
Usage : tools/deploy-android.sh -s <serie> [--oui] [--paquet <dir>] [--distant <dir>]

  -s, --serie <serie>   numero de serie adb, ip:port, ou NOM de liseuse
                        (tools/liseuses.conf : l'IP est retrouvee par MAC).
                        OBLIGATOIRE, sans valeur par defaut.
      --oui             execute reellement. Sans cette option : simulation
                        (les commandes adb de modification sont seulement
                        affichees).
      --paquet <dir>    paquet a deployer (defaut : construit a la volee par
                        tools/package-plugin.sh dans un dossier temporaire).
      --distant <dir>   dossier distant (defaut :
                        /sdcard/koreader/plugins/boardgames.koplugin).
  -h, --help            affiche cette aide.

Seul le dossier distant ci-dessus est supprime puis remplace ; les sauvegardes
(*.sav) et reglages de KOReader ne sont jamais touches.
EOF
}

while [ $# -gt 0 ]; do
  case "$1" in
    -s|--serie)
      [ $# -ge 2 ] || die "-s/--serie attend une valeur"
      SERIE="$2"; shift 2 ;;
    --oui) EXECUTER=1; shift ;;
    --paquet)
      [ $# -ge 2 ] || die "--paquet attend une valeur"
      PAQUET="$2"; shift 2 ;;
    --distant)
      [ $# -ge 2 ] || die "--distant attend une valeur"
      DEST="$2"; shift 2 ;;
    -h|--help) usage; exit 0 ;;
    *) die "argument inconnu : '$1' (voir --help)" ;;
  esac
done

[ -n "$SERIE" ] || die "-s <serie> est obligatoire (aucun appareil par defaut)"

# -s accepte aussi un NOM de liseuse de tools/liseuses.conf (ex. « hibreak ») :
# son IP courante est retrouvee par adresse MAC (les IP changent avec le
# reseau), puis on se connecte en adb sur <ip>:5555.
if [ -r "$HERE/liseuses.conf" ] && awk -v n="$SERIE" '$1 == n { f = 1 } END { exit !f }' "$HERE/liseuses.conf"; then
  ip_liseuse="$("$HERE/trouver-liseuse.sh" "$SERIE")" || die "liseuse '$SERIE' introuvable sur le reseau local"
  SERIE="$ip_liseuse:5555"
  log "liseuse retrouvee par MAC : $SERIE"
  adb connect "$SERIE" >&2 || die "adb connect $SERIE a echoue"
fi

# Garde-fou sur la destination : chemin absolu, dossier precis du plugin.
case "$DEST" in
  /sdcard/koreader/plugins/*) : ;;
  *) die "destination refusee (attendu /sdcard/koreader/plugins/...) : '$DEST'" ;;
esac
case "$DEST" in
  *..*|*" "*|*"/") die "destination refusee : '$DEST'" ;;
esac

# --- Paquet local ------------------------------------------------------------

paquet_tmp=""
if [ -z "$PAQUET" ]; then
  paquet_tmp="$(mktemp -d)"
  trap 'rm -rf "$paquet_tmp"' EXIT
  PAQUET="$paquet_tmp/boardgames.koplugin"
  log "construction du paquet a la volee..."
  "$HERE/package-plugin.sh" "$PAQUET" >/dev/null
fi
[ -d "$PAQUET" ] || die "paquet introuvable : $PAQUET"

# Chemins RELATIFS des fichiers du paquet, tries : c'est la reference de la
# verification distante (on compare des chemins, pas seulement un nombre).
liste_locale() {
  ( cd "$1" && find . -type f -print | sed 's|^\./||' | LC_ALL=C sort )
}
liste_local="$(liste_locale "$PAQUET")"
nb_local="$(printf '%s\n' "$liste_local" | grep -c . || true)"
[ "$nb_local" -gt 0 ] || die "paquet vide : $PAQUET"

if [ "$EXECUTER" -eq 1 ]; then
  log "MODE REEL : les commandes adb vont etre executees sur '$SERIE'."
else
  log "SIMULATION (aucune modification ; ajouter --oui pour executer)."
fi

# --- Verification de l'appareil (lecture seule, executee dans tous les cas) --

if ! etat="$(adb -s "$SERIE" get-state 2>/dev/null)"; then
  die "appareil '$SERIE' injoignable (adb -s $SERIE get-state a echoue)"
fi
etat="$(printf '%s' "$etat" | tr -d '\r\n')"
[ "$etat" = "device" ] || die "appareil '$SERIE' non pret (etat '$etat')"
modele="$(adb -s "$SERIE" getprop ro.product.model 2>/dev/null | tr -d '\r\n' || true)"
log "appareil '$SERIE' : etat=device, modele='${modele:-inconnu}'"
if [ "$EXECUTER" -eq 1 ]; then
  log "confirmez qu'il s'agit du BON appareil avant toute modification."
fi

# --- Remplacement propre -----------------------------------------------------

# adb_agir <args...> : execute seulement en mode reel, sinon affiche.
adb_agir() {
  if [ "$EXECUTER" -eq 1 ]; then
    adb -s "$SERIE" "$@"
  else
    echo "+ adb -s $SERIE $*"
  fi
}

adb_agir shell rm -rf -- "$DEST"
adb_agir shell mkdir -p -- "$DEST"
adb_agir push "$PAQUET/." "$DEST/"

# --- Verification distante ---------------------------------------------------
#
# On compare des CHEMINS RELATIFS comptes RECURSIVEMENT (paquet local vs
# $DEST distant) : un simple `ls -1` ne voyait que le premier niveau et
# signalait a tort une incoherence des qu'un sous-dossier existait
# (docs/regles/*.md).

# relatif_dist <chemin> : retire le prefixe absolu de $DEST (ou "./").
relatif_dist() {
  case "$1" in
    "$DEST"/*) printf '%s\n' "${1#"$DEST"/}" ;;
    /*) printf '%s\n' "${1#/}" ;;
    ./*) printf '%s\n' "${1#./}" ;;
    *) printf '%s\n' "$1" ;;
  esac
}

# Repli quand l'appareil n'a pas `find` : parcours recursif avec `ls -1p`
# (chaque sous-dossier est suffixe d'un « / »). La pile est une chaine dont
# les elements sont separes par des retours a la ligne.
liste_repli() {
  local pile="$1" dir e
  while [ -n "$pile" ]; do
    dir="${pile%%$'\n'*}"
    if [ "$dir" = "$pile" ]; then pile=""; else pile="${pile#*$'\n'}"; fi
    while IFS= read -r e; do
      e="${e%$'\r'}"
      [ -n "$e" ] || continue
      case "$e" in
        */)
          if [ -n "$pile" ]; then
            pile="$pile"$'\n'"$dir/${e%/}"
          else
            pile="$dir/${e%/}"
          fi ;;
        *) relatif_dist "$dir/$e" ;;
      esac
    done < <(adb -s "$SERIE" shell ls -1p "$dir" 2>/dev/null || true)
  done
}

# liste_distante : chemins relatifs des fichiers distants, tries.
liste_distante() {
  local brut
  if brut="$(adb -s "$SERIE" shell find "$DEST" -type f 2>/dev/null)" \
     && ! printf '%s\n' "$brut" | grep -qiE '(not found|inaccessible|no such file|permission denied)'; then
    printf '%s\n' "$brut" | tr -d '\r' | while IFS= read -r l; do
      [ -n "$l" ] || continue
      relatif_dist "$l"
    done | LC_ALL=C sort
  else
    log "find indisponible a distance : repli sur un parcours ls -1p recursif"
    liste_repli "$DEST" | LC_ALL=C sort
  fi
}

if [ "$EXECUTER" -eq 1 ]; then
  liste_distant="$(liste_distante)"
  nb_distant="$(printf '%s\n' "$liste_distant" | grep -c . || true)"
  log "fichiers pousses : $nb_local, listes a distance : $nb_distant"
  if [ "$liste_distant" != "$liste_local" ]; then
    f_local="$(mktemp)"
    f_dist="$(mktemp)"
    printf '%s\n' "$liste_local" > "$f_local"
    printf '%s\n' "$liste_distant" > "$f_dist"
    while IFS= read -r f; do
      if [ -n "$f" ]; then log "  absent a distance : $f"; fi
    done <<< "$(LC_ALL=C comm -23 "$f_local" "$f_dist" || true)"
    while IFS= read -r f; do
      if [ -n "$f" ]; then log "  en trop a distance : $f"; fi
    done <<< "$(LC_ALL=C comm -13 "$f_local" "$f_dist" || true)"
    rm -f "$f_local" "$f_dist"
    die "incoherence : $nb_local fichier(s) local(aux) vs $nb_distant distant(s)"
  fi
  log "deploiement termine : $nb_local fichiers dans $DEST"
else
  echo "+ adb -s $SERIE shell find $DEST -type f"
  log "simulation terminee : aucune modification effectuee ($nb_local fichiers seraient pousses)."
fi
exit 0
