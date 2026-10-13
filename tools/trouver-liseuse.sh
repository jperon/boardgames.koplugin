#!/usr/bin/env bash
# Retrouve l'adresse IPv4 courante d'une liseuse d'après son adresse MAC
# (tools/liseuses.conf), car les IP changent avec le réseau.
#
# Usage :
#   tools/trouver-liseuse.sh <nom|MAC>   affiche l'IPv4 (code 1 si introuvable)
#   tools/trouver-liseuse.sh --liste     affiche « nom MAC IP|? » pour chaque liseuse
#
# Méthode : la table de voisinage (`ip neigh`) est consultée d'abord ; à défaut
# le(s) sous-réseau(x) local(aux) sont balayés (ping parallèle) puis la table
# est relue. Lecture seule : aucune modification de l'ordinateur ni des liseuses.
set -euo pipefail

HERE="$(cd "$(dirname "$0")" && pwd)"
CONF="${LISEUSES_CONF:-$HERE/liseuses.conf}"

die() { echo "trouver-liseuse: erreur: $*" >&2; exit 1; }

minuscule() { printf '%s' "$1" | tr 'A-F' 'a-f'; }

# MAC -> IPv4 d'après la table de voisinage ; vide si absente.
ip_depuis_mac() {
  local mac
  mac="$(minuscule "$1")"
  ip -4 neigh show 2>/dev/null | awk -v m="$mac" '
    tolower($5) == m && $6 != "FAILED" && $6 != "INCOMPLETE" { print $1; exit }'
}

# Sous-réseaux IPv4 locaux directement connectés, sur des interfaces RÉELLES
# (ni docker, ni VPN/tunnels, ni ponts virtuels), jamais plus larges qu'un /22.
sous_reseaux() {
  ip -4 -o route show scope link 2>/dev/null | awk '
    $1 ~ /\// && $3 !~ /^(docker|br-|veth|virbr|tun|tap|n2n|tailscale|ygg|wg|lo)/ {
      split($1, a, "/")
      if (a[2] + 0 >= 22) print $1
    }'
}

# Balayage : un ping par hôte, en parallèle. Même sans réponse ICMP, la
# résolution ARP laisse l'entrée dans la table de voisinage, seule lue ensuite.
balayer() {
  local reseau base
  while read -r reseau; do
    [ -n "$reseau" ] || continue
    base="${reseau%.*}"
    case "${reseau#*/}" in
      24) seq 1 254 | xargs -P 128 -I{} ping -c1 -W1 "$base.{}" >/dev/null 2>&1 || true ;;
      *)  # /22 et /23 : adresses via nmap -sL (liste sans envoi), puis ping.
          nmap -sL -n "$reseau" 2>/dev/null | awk '/Nmap scan report/ {print $5}' |
            xargs -P 128 -I{} ping -c1 -W1 {} >/dev/null 2>&1 || true ;;
    esac
  done < <(sous_reseaux)
}

# Résout un nom (ou une MAC) vers une MAC.
mac_de() {
  local arg="$1" nom mac
  if printf '%s' "$arg" | grep -Eqi '^([0-9a-f]{2}:){5}[0-9a-f]{2}$'; then
    minuscule "$arg"; return 0
  fi
  [ -r "$CONF" ] || die "fichier de correspondance illisible : $CONF"
  while read -r nom mac _; do
    case "$nom" in ''|'#'*) continue ;; esac
    if [ "$nom" = "$arg" ]; then minuscule "$mac"; return 0; fi
  done < "$CONF"
  return 1
}

trouver() {
  local mac ip
  mac="$(mac_de "$1")" || die "liseuse inconnue : '$1' (voir $CONF)"
  ip="$(ip_depuis_mac "$mac")"
  if [ -z "$ip" ]; then
    balayer
    ip="$(ip_depuis_mac "$mac")"
  fi
  [ -n "$ip" ] || return 1
  printf '%s\n' "$ip"
}

case "${1:-}" in
  ''|-h|--help)
    sed -n '2,12p' "$0" | sed 's/^# \{0,1\}//'
    [ -n "${1:-}" ] || exit 1
    exit 0 ;;
  --liste)
    [ -r "$CONF" ] || die "fichier de correspondance illisible : $CONF"
    balayer
    while read -r nom mac _; do
      case "$nom" in ''|'#'*) continue ;; esac
      ip="$(ip_depuis_mac "$mac")"
      printf '%s %s %s\n' "$nom" "$mac" "${ip:-?}"
    done < "$CONF" ;;
  *) trouver "$1" ;;
esac
