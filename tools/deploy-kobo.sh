#!/usr/bin/env bash
# Deploie le paquet du plugin boardgames sur la Kobo (SSH root).
#
# SECURITE : simulation par defaut (--oui pour executer). Procedure sure :
#   1. sauvegarde locale de l'ancien plugin (scp) ;
#   2. envoi du paquet dans <plugin>.nouveau (tar sur ssh) ;
#   3. comparaison des empreintes md5 (listes TRIEES : le tri distant et local
#      different, jamais comparer un md5 global) ;
#   4. seulement si identiques : echange par `mv`, l'ancien est conserve en
#      <plugin>.avant-<date> (ignore par KOReader : pas d'extension .koplugin).
#   5. on ne garde que les GARDER (2) sauvegardes les plus recentes, sur la
#      Kobo (<plugin>.avant-*) comme en local (/tmp/bg-e2e/backup-kobo-*).
# Les sauvegardes de parties et reglages (hors du dossier du plugin) ne sont
# jamais touches. KOReader n'est PAS redemarre : c'est a l'utilisateur de le faire.
#
# L'adresse est retrouvee par MAC (tools/liseuses.conf, nom « kobo ») ; on peut
# la forcer avec --hote root@<ip>.
#
# Usage : tools/deploy-kobo.sh [--oui] [--paquet <dir>] [--hote root@ip] [--sauvegarde <dir>]
set -euo pipefail

HERE="$(cd "$(dirname "$0")" && pwd)"
EXECUTER=0
PAQUET=""
HOTE=""
SAUV=""
PLUGINS="/mnt/onboard/.adds/koreader/plugins"
NOM="boardgames.koplugin"

log() { echo "deploy-kobo: $*" >&2; }
die() { echo "deploy-kobo: erreur: $*" >&2; exit 1; }

while [ $# -gt 0 ]; do
  case "$1" in
    --oui) EXECUTER=1; shift ;;
    --paquet) [ $# -ge 2 ] || die "--paquet attend une valeur"; PAQUET="$2"; shift 2 ;;
    --hote) [ $# -ge 2 ] || die "--hote attend une valeur"; HOTE="$2"; shift 2 ;;
    --sauvegarde) [ $# -ge 2 ] || die "--sauvegarde attend une valeur"; SAUV="$2"; shift 2 ;;
    --nom) [ $# -ge 2 ] || die "--nom attend une valeur"; NOM="$2"; shift 2 ;;
    -h|--help) sed -n '2,24p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
    *) die "argument inconnu : '$1'" ;;
  esac
done

case "$NOM" in
  *.koplugin) : ;;
  *) die "nom refuse (attendu *.koplugin) : '$NOM'" ;;
esac
case "$NOM" in */*|*..*|*" "*) die "nom refuse : '$NOM'" ;; esac

if [ -z "$HOTE" ]; then
  ip="$("$HERE/trouver-liseuse.sh" kobo)" || die "Kobo introuvable sur le reseau local"
  HOTE="root@$ip"
  log "Kobo retrouvee par MAC : $HOTE"
fi

SSH=(ssh -q -o BatchMode=yes -o ConnectTimeout=10 "$HOTE")

paquet_tmp=""
if [ -z "$PAQUET" ]; then
  paquet_tmp="$(mktemp -d)"
  trap 'rm -rf "$paquet_tmp"' EXIT
  PAQUET="$paquet_tmp/pkg"
  log "construction du paquet a la volee..."
  "$HERE/package-plugin.sh" "$PAQUET" >/dev/null
fi
[ -d "$PAQUET" ] || die "paquet introuvable : $PAQUET"
nb="$(find "$PAQUET" -type f | wc -l | tr -d ' ')"
[ "$nb" -gt 0 ] || die "paquet vide : $PAQUET"

"${SSH[@]}" "test -d $PLUGINS" || die "Kobo injoignable ou dossier des plugins absent ($HOTE:$PLUGINS)"
log "Kobo joignable ; $nb fichiers a deployer."

if [ "$EXECUTER" -ne 1 ]; then
  log "SIMULATION : aucune modification (ajouter --oui). Etapes prevues : sauvegarde, envoi dans $NOM.nouveau, controle md5, echange."
  exit 0
fi

stamp="$(date +%Y%m%d-%H%M%S)"
SAUV="${SAUV:-/tmp/bg-e2e/backup-kobo-$stamp}"

if "${SSH[@]}" "test -d $PLUGINS/$NOM"; then
  mkdir -p "$SAUV"
  scp -q -r "$HOTE:$PLUGINS/$NOM" "$SAUV/" || die "sauvegarde impossible"
  log "sauvegarde locale : $SAUV ($(find "$SAUV" -type f | wc -l | tr -d ' ') fichiers)"
else
  log "aucun plugin installe : pas de sauvegarde (premiere installation)"
fi

"${SSH[@]}" "rm -rf $PLUGINS/$NOM.nouveau && mkdir -p $PLUGINS/$NOM.nouveau"
tar -C "$PAQUET" -cf - . | "${SSH[@]}" "tar -C $PLUGINS/$NOM.nouveau -xf -"

loc="$(cd "$PAQUET" && find . -type f | xargs md5sum | sort)"
dist="$("${SSH[@]}" "cd $PLUGINS/$NOM.nouveau && find . -type f | xargs md5sum" | sort)"
if [ "$loc" != "$dist" ]; then
  die "empreintes differentes : echange ANNULE (le plugin actif est intact ; $NOM.nouveau reste sur la Kobo)"
fi
log "empreintes identiques ($nb fichiers)"

ancien=0
"${SSH[@]}" "test -d $PLUGINS/$NOM" && ancien=1
"${SSH[@]}" "cd $PLUGINS && { [ ! -d $NOM ] || mv $NOM $NOM.avant-$stamp; } && mv $NOM.nouveau $NOM"
if [ "$ancien" -eq 1 ]; then
  log "echange fait ; ancienne version conservee : $NOM.avant-$stamp."
else
  log "installation faite."
fi

# Au plus GARDER sauvegardes par machine : les plus anciennes sont supprimees
# (les noms horodates AAAAMMJJ-HHMMSS se trient chronologiquement).
GARDER=2
"${SSH[@]}" "cd $PLUGINS && ls -d $NOM.avant-* 2>/dev/null | sort -r | awk 'NR > $GARDER' | while read -r d; do rm -rf \"\$d\"; done"
ls -d /tmp/bg-e2e/backup-kobo-* 2>/dev/null | sort -r | awk -v n=$GARDER 'NR > n' | while read -r d; do rm -rf "$d"; done
log "sauvegardes conservees : $GARDER au plus (Kobo et locale)."
log "Redemarrer KOReader pour charger la nouvelle version."
