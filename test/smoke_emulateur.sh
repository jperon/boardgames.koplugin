#!/bin/sh
# Test de fumée DANS L'ÉMULATEUR KOReader (écran virtuel Xvfb, aucune fenêtre chez l'utilisateur).
#
# Usage : test/smoke_emulateur.sh <jeu> [étape ...]
#   <jeu>  : 0 Chess, 1 Checkers, 2 Othello, 3 Rithmomachia, 4 Latrunculorum
#   étape  : "click X Y"  clic gauche aux coordonnées de l'écran 800x1100
#            "wait S"     attend S secondes
#            "shot NOM"   capture d'écran -> $OUT/NOM.png
#            "key K"      envoie une touche (xdotool key)
#
# Le script teste le code du worktree COURANT (celui qui contient ce script) :
# il redirige temporairement le lien plugins/boardgames.koplugin de l'émulateur vers lui,
# lance l'émulateur, ouvre Outils > Board Games > <jeu>, joue les étapes, puis cherche
# dans le journal Traceback / "attempt to" / "luajit:". Code de sortie 0 = rien trouvé,
# 1 = erreur (le journal pertinent est affiché). Un verrou sérialise les exécutions.
# Variables : KOROOT (checkout KOReader), OUT (dossier de sortie), DISPLAY_NUM (défaut 98).
#
# Coordonnées utiles (écran 800x1100) : menu = clic (400,50), page suivante (500,823),
# entrée Board Games (200,276) ; jeux dans le sous-menu y = 138 + 69*<jeu>.
# Dialogue contre la machine : « Contre la machine » (400,590), « Deux joueurs » (400,653) ;
# couleur : blancs (400,558), noirs (400,621), hasard (400,684) ; niveau : 1 à 5 sur la
# rangée y=590 (x = 117, 259, 400, 542, 685), 6 à 10 sur la rangée y=653.
set -u
HERE=$(cd "$(dirname "$0")/.." && pwd)
KOROOT=${KOROOT:-/home/jacques/programmes/liseuse/koreader}
OUT=${OUT:-/tmp/bg-smoke-$$}
D=${DISPLAY_NUM:-98}
GAME=${1:?jeu manquant (0..4)}; shift
mkdir -p "$OUT"
EMU="$KOROOT/koreader-emulator-x86_64-unknown-linux-gnu-debug/koreader"
LINK="$EMU/plugins/boardgames.koplugin"
LOG="$OUT/emulateur.log"

exec 9>/tmp/bg-emulateur.lock
flock 9

ORIG=$(readlink "$LINK")
restore() {
  [ -n "${EPID:-}" ] && kill "$EPID" 2>/dev/null
  pkill -f "[l]uajit ./reader.lua" 2>/dev/null
  pkill -f "[k]oreader-run-custom-plugins" 2>/dev/null
  ln -sfn "$ORIG" "$LINK"
  [ -n "${XPID:-}" ] && kill "$XPID" 2>/dev/null
}
trap restore EXIT INT TERM
ln -sfn "$HERE" "$LINK"

Xvfb ":$D" -screen 0 1100x1500x24 -nolisten tcp >"$OUT/xvfb.log" 2>&1 &
XPID=$!
sleep 2
export DISPLAY=":$D"
unset WAYLAND_DISPLAY
( cd "$KOROOT" && SDL_VIDEODRIVER=x11 NO_BUILD=1 nix run .#run-custom-plugins -- -W 800 -H 1100 >"$LOG" 2>&1 ) &
EPID=$!

# attend le premier rafraîchissement d'écran (max 120 s)
i=0
while [ $i -lt 120 ]; do
  grep -q "refresh on logical rectangle" "$LOG" 2>/dev/null && break
  grep -q "Traceback\|attempt to\|luajit:" "$LOG" 2>/dev/null && break
  sleep 1; i=$((i+1))
done
sleep 3

click() { xdotool mousemove "$1" "$2" click 1; sleep 2; }
click 400 50          # menu
click 500 823         # page 2 de l'onglet Outils
click 200 276         # Board Games
click 120 $((138 + 69 * GAME))   # le jeu

run_step() {
  set -- $1
  case "$1" in
    click) click "$2" "$3" ;;
    wait)  sleep "$2" ;;
    shot)  import -window root "$OUT/$2.png" ;;
    key)   xdotool key "$2"; sleep 1 ;;
    *)     echo "étape inconnue : $*" >&2 ;;
  esac
}
for etape in "$@"; do run_step "$etape"; done

sleep 3
import -window root "$OUT/final.png" 2>/dev/null
if grep -q "Traceback\|attempt to\|luajit:\|stack traceback" "$LOG"; then
  echo "ÉCHEC : erreur dans l'émulateur (journal : $LOG)"
  grep -n -B1 -A8 "luajit:\|attempt to\|stack traceback" "$LOG" | head -40
  exit 1
fi
echo "OK : aucune erreur dans le journal ($LOG ; captures dans $OUT)"
exit 0
