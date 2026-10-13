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
nb_local="$(find "$PAQUET" -type f | wc -l | tr -d ' ')"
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

if [ "$EXECUTER" -eq 1 ]; then
  listing="$(adb -s "$SERIE" shell ls -1 "$DEST" 2>/dev/null | tr -d '\r' || true)"
  nb_distant="$(printf '%s\n' "$listing" | grep -c . || true)"
  log "fichiers pousses : $nb_local, listes a distance : $nb_distant"
  if [ "$nb_distant" != "$nb_local" ]; then
    die "incoherence : $nb_local fichier(s) local(aux) vs $nb_distant distant(s)"
  fi
  log "deploiement termine : $nb_local fichiers dans $DEST"
else
  echo "+ adb -s $SERIE shell ls -1 $DEST"
  log "simulation terminee : aucune modification effectuee ($nb_local fichiers seraient pousses)."
fi
exit 0
