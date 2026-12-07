#!/bin/sh
# Test de fumée DANS L'ÉMULATEUR KOReader (écran virtuel Xvfb, aucune fenêtre chez l'utilisateur).
#
# Usage : test/smoke_emulateur.sh <jeu> [étape ...]
#   <jeu>  : nom (chess, chess960, checkers, dames, othello, rithmomachia, latrunculorum, go, traversal) ou indice
#            dans le sous-menu Board Games (0 Chess, 1 Chess 960, 2 Checkers, 3 Dames,
#            4 Othello, 5 Rithmomachia, 6 Latrunculorum, 7 Go, 8 Traversal). Préfère le NOM :
#            l'ordre du menu a déjà changé une fois (ajout de Chess 960).
#   étape  : "click X Y"  clic gauche aux coordonnées de l'écran 800x1100
#            "wait S"     attend S secondes
#            "shot NOM"   capture d'écran -> $OUT/NOM.png
#            "key K"      envoie une touche (xdotool key)
#            "hold X Y"   appui long (1,5 s) aux coordonnées
#
# Le script teste le code du worktree COURANT (celui qui contient ce script) : il redirige
# temporairement le lien plugins/boardgames.koplugin de l'émulateur vers lui, lance
# l'émulateur, ouvre Outils > Board Games > <jeu>, joue les étapes, puis cherche dans le
# journal Traceback / "attempt to" / "luajit:". Code de sortie : 0 = rien trouvé, 1 = erreur
# Lua dans le journal (affichée), 2 = l'émulateur n'a pas démarré (jamais un faux OK).
# Un verrou sérialise les exécutions. Une capture est enregistrée après chaque clic de
# navigation ($OUT/clicN.png). Les messages `require("logger").warn("TRACE ...")` d'un plugin
# apparaissent dans $OUT/emulateur.log (io.stderr n'y arrive pas).
# Variables : KOROOT (checkout KOReader), OUT (dossier de sortie), DISPLAY_NUM (défaut 98),
# SMOKE_W / SMOKE_H : taille de l'écran simulé (défaut 800x1100) ; SMOKE_NAV="x,y;x,y;..." remplace les
# clics de navigation vers le jeu (menu, onglet Outils, page, Board Games, jeu) quand l'écran n'est
# pas 800x1100 (les positions du menu KOReader changent).
# SMOKE_NOSAVES=1 : efface les sauvegardes de parties ET les réglages des jeux (*.sav,
# bg_reglages_*.lua et leurs .old) avant de lancer, pour tester l'ouverture « sans partie
# en cours » et sans réglage mémorisé (taille du goban…). Sans elle, ces fichiers sont
# CONSERVÉS d'un lancement à l'autre (utile pour tester la reprise d'une partie en cours).
#
# ATTENTION : la fenêtre de l'émulateur est décalée de +34 px en y dans l'écran virtuel (bande noire
# de 34 px en haut) : un clic sur un élément situé en (x, y) dans le repère KOReader se fait en
# (x, y+34) ; les captures sont en repère racine (elles montrent déjà ce décalage).
#
# Coordonnées utiles (écran 800x1100) : menu = clic (400,50), onglet Outils (250,70), page
# suivante (500,823), entrée Board Games (200,276) ; jeux dans le sous-menu y = 138 + 69*<jeu>.
# Dialogue contre la machine : « Contre la machine » (400,590), « Deux joueurs » (400,653) ;
# couleur : blancs (400,558), noirs (400,621), hasard (400,684) ; niveau : 1 à 5 sur la
# rangée y=590 (x = 117, 259, 400, 542, 685), 6 à 10 sur la rangée y=653.
set -u
HERE=$(cd "$(dirname "$0")/.." && pwd)
# Racine du checkout KOReader DÉRIVÉE de l'emplacement de ce script (portable,
# plus de chemin d'une autre machine) : le script est dans
# <racine>/liseuse/wt/<worktree>/test/ (3 niveaux sous la racine liseuse) ou
# <racine>/koreader/custom_plugins/boardgames.koplugin/test/ (3 niveaux sous koreader).
# Surcharge possible par l'environnement : KOROOT=... test/smoke_emulateur.sh <jeu>
RACINE=$(cd "$(dirname "$0")/../../.." && pwd)
if [ -d "$RACINE/koreader" ]; then KOROOT=${KOROOT:-$RACINE/koreader}; else KOROOT=${KOROOT:-$RACINE}; fi
OUT=${OUT:-/tmp/bg-smoke-$$}
D=${DISPLAY_NUM:-98}
GAME=${1:?jeu manquant (nom ou 0..6)}; shift
case "$GAME" in
  chess) GAME=0 ;; chess960) GAME=1 ;; checkers) GAME=2 ;; dames) GAME=3 ;;
  othello) GAME=4 ;; rithmomachia) GAME=5 ;; latrunculorum) GAME=6 ;;
  go) GAME=7 ;; traversal) GAME=8 ;;
esac
EMU="$KOROOT/koreader-emulator-x86_64-unknown-linux-gnu-debug/koreader"
LINK="$EMU/plugins/boardgames.koplugin"
LOG="$OUT/emulateur.log"

# Sur un émulateur neuf, $EMU/plugins est encore un lien vers le dossier plugins/
# du checkout KOReader : créer notre lien écrirait dans ce dépôt et le restore
# laisserait un lien cassé. Refuser avant toute modification.
if [ -L "$EMU/plugins" ]; then
  echo "ÉCHEC : $EMU/plugins est un lien vers le dépôt KOReader ; il faut un vrai dossier" >&2
  exit 2
fi

mkdir -p "$OUT"

exec 9>/tmp/bg-emulateur.lock
flock 9

# $EMU est le dossier de données de KOReader (DataStorage:getDataDir). On y efface
# les parties (<nom>.sav, <nom>_config.sav) ET les réglages (bg_reglages_<nom>.lua) :
# ces derniers mémorisent notamment la taille du goban, sinon le jeu roulaillerait sur
# un état ancien au lieu de l'état neuf demandé. On efface AUSSI les sauvegardes
# « .old » : luasettings.lua (l. 36-39) relit <fichier>.old quand <fichier> manque,
# ce qui ressusciterait sinon les réglages du lancement précédent.
if [ "${SMOKE_NOSAVES:-}" = 1 ]; then
  rm -f "$EMU"/*.sav "$EMU"/bg_reglages_*.lua "$EMU"/bg_reglages_*.lua.old
fi

ORIG=$(readlink "$LINK")
# Quand $LINK n'existait pas, c'est ce script qui l'a créé : restore doit le supprimer
# (rien à rétablir). Quand il existait, on restaure sa cible d'origine comme avant.
LINK_NEW=0
if [ ! -e "$LINK" ] && [ ! -L "$LINK" ]; then
  LINK_NEW=1
fi
restore() {
  # tue tout le groupe de processus de l'émulateur (lancé via setsid) ; jamais de pkill -f
  [ -n "${EPID:-}" ] && kill -- "-$EPID" 2>/dev/null
  if [ "$LINK_NEW" = 1 ]; then
    rm -f "$LINK"
  else
    ln -sfn "$ORIG" "$LINK"
  fi
  [ -n "${XPID:-}" ] && kill "$XPID" 2>/dev/null
}
trap restore EXIT INT TERM
ln -sfn "$HERE" "$LINK"

# (Le dossier personnel est passé en argument : sans lui KOReader démarre sur l'historique.)
# On NE passe PAS par `make run` / `nix run .#run` : l'étape « Install plugins »
# fait `rm -rf plugins` puis recrée les liens vers custom_plugins/, ce qui écraserait la
# redirection ci-dessus (on testerait alors le code du checkout principal, pas le worktree).
# On lance donc luajit directement, avec l'environnement lu dans le script
# `koreader-run` (PATH des outils, bibliothèque SDL3, pilote X11). Il est déjà dans
# /nix/store : on le cherche (le plus récent) plutôt que de réévaluer le flake
# (`nix eval` peut relancer des téléchargements du SDK Android).
WRAPPER=$(ls -t /nix/store/*-koreader-run/bin/koreader-run 2>/dev/null | head -1)
[ -r "$WRAPPER" ] || WRAPPER=$(cd "$KOROOT" && nix eval --raw .#apps.x86_64-linux.run.program 2>/dev/null)
[ -r "$WRAPPER" ] || { echo "ÉCHEC : script nix run introuvable" >&2; exit 2; }
SDL_LIB=$(grep -o '/nix/store/[^:]*sdl3-[^:]*-lib/lib' "$WRAPPER" | head -1)
WPATH=$(grep '^export PATH=' "$WRAPPER" | head -1 | sed 's/^export PATH=//; s/^"//; s/"$//; s/:\$PATH$//')

Xvfb ":$D" -screen 0 1100x1500x24 -nolisten tcp >"$OUT/xvfb.log" 2>&1 &
XPID=$!
sleep 2
export DISPLAY=":$D"
unset WAYLAND_DISPLAY

setsid env PATH="$WPATH:$PATH" LC_MESSAGES=C SDL_VIDEODRIVER=x11 \
  EMULATE_READER_W=${SMOKE_W:-800} EMULATE_READER_H=${SMOKE_H:-1100} EMULATE_READER_DPI=160 \
  LD_LIBRARY_PATH="$SDL_LIB:${LD_LIBRARY_PATH:-}" \
  sh -c 'cd "$1" && exec ./luajit reader.lua -d "$2"' sh "$EMU" "$HOME" >"$LOG" 2>&1 &
EPID=$!

# attend le premier rafraîchissement d'écran (max 120 s)
i=0
while [ $i -lt 120 ]; do
  grep -q "refresh on logical rectangle" "$LOG" 2>/dev/null && break
  grep -q "luajit:" "$LOG" 2>/dev/null && break
  sleep 1; i=$((i+1))
done
sleep 3
if ! grep -q "refresh on logical rectangle" "$LOG"; then
  echo "ÉCHEC : l'émulateur n'a pas démarré (journal : $LOG)"; tail -15 "$LOG"; exit 2
fi

for w in $(xdotool search --onlyvisible --name . 2>/dev/null); do xdotool windowmove $w 0 34; done; sleep 2; import -window root "$OUT/start.png"
NAV=0
click() {
  xdotool mousemove "$1" "$2" click 1; sleep 2
  NAV=$((NAV+1)); import -window root "$OUT/clic$NAV.png" 2>/dev/null
}
if [ -n "${SMOKE_NAV:-}" ]; then
  # navigation personnalisée : "x,y;x,y;..." (le dernier clic doit ouvrir le jeu)
  OLDIFS=$IFS; IFS=';'; for xy in $SMOKE_NAV; do IFS=$OLDIFS; click "${xy%,*}" "${xy#*,}"; IFS=';'; done; IFS=$OLDIFS
else
  click 400 50                      # menu
  click 250 70                      # onglet Outils (KOReader mémorise le dernier onglet)
  click 500 823                     # page 2 de l'onglet Outils
  click 200 276                     # Board Games
  click 120 $((138 + 69 * GAME))    # le jeu
fi

run_step() {
  set -- $1
  case "$1" in
    click) click "$2" "$3" ;;
    wait)  sleep "$2" ;;
    shot)  import -window root "$OUT/$2.png" ;;
    key)   xdotool key "$2"; sleep 1 ;;
    hold)  xdotool mousemove "$2" "$3" mousedown 1; sleep 1.5; xdotool mouseup 1; sleep 2 ;;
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
