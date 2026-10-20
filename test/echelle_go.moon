-- test/echelle_go.moon
-- MESURE de l'echelle d'analyse du Go (`def.echelle_analyse`, K de la
-- logistique `wp = 1/(1 + exp(-score/K))` de bg_analyse).
--
-- Ce que mesure ce script, et pourquoi :
--   bg_analyse attend un SCORE par position (cf. `Analyse.wp_depuis_score`).
--   Pour le Go, le seul juge disponible est notre propre moteur : `ai_go`
--   evalue une position par le DECOMPTE CHINOIS (marge de points, komi compris —
--   voir `ai_go.score_surface` : points[1] - (points[2] + komi)), et le MCTS
--   maximise cette marge. L'echelle est donc calibree dans l'unite naturelle
--   du Go : la MARGE, en points.
--   Pour chaque position k d'une partie MCTS contre MCTS, on releve le coup
--   rendu par le moteur (le « meilleur ») puis la marge, en POINTS DU JOUEUR
--   AU TRAIT apres ce coup ; on en prend la valeur absolue. La mediane de ces
--   |score| est K (comme pour l'Othello : `echelle_analyse: 31`, mesuree de la
--   meme facon sur des parties machine contre machine).
--
-- Protocole (deterministe, aucun `math.random` : la graine est portee par la
-- position du moteur, `ai_go.aleatoire`) :
--   * 3 parties, 9x9, MCTS contre MCTS, komi 7,5 (regle chinoise) ;
--   * graines 20261016, 20261017, 20261018 pour les trois parties ;
--   * graine d'une position = graine de la partie + 100 * numero du demi-coup ;
--   * `iterations_max = 400` simulations par demi-coup (budget borne : le
--     script doit tenir en moins de deux minutes sur une machine de bureau) ;
--   * 60 demi-coups maximum par partie, arret des la deuxieme suite de
--     passages.
--
-- Usage :
--   moonc test/echelle_go.moon && LUA_PATH='./?.lua;./test/?.lua;;' luajit test/echelle_go.lua
import clock from os
import floor from math

-- Double de datastorage, comme dans les tests (test/helpers.lua le preload).
package.loaded["datastorage"] = require "test.datastorage_stub"
os.execute "mkdir -p tests/tmp"
import format from string
import concat from table

BgGo = require "bg_go"
AiGo = require "ai_go"
Score = require "bg_go_score"

TAILLE = 9
-- Meme valeur que la production, lue a sa source.
KOMI = AiGo.KOMI
GRAINES = {20261016, 20261017, 20261018}
ITERATIONS = 400
MAX_DEMI_COUP = 60

-- Le moteur, borne en iterations (comme la couture `MOD.MOTEUR_TEST` des
-- tests de l'interface).
moteur = (graine) ->
  position = AiGo.nouveau {
    taille: BgGo.taille
    plateau: BgGo.plateau
    joueur: BgGo.joueur
    vues: BgGo.vues
    komi: KOMI
    graine: graine
  }
  m = AiGo.moteur position, 1, {iterations_max: ITERATIONS}
  fini = false
  coup = nil
  while not fini
    fini, coup = m\avancer 1e9
  coup

-- Marge chinoise, en points DU JOUEUR AU TRAIT apres application du coup.
-- L'etat de la partie est restaure (instantane pris avant, puis `importer`).
marge_du_coup = (coup, position) ->
  aide = BgGo\exporter!
  if coup == 0
    BgGo\passer!
  else
    x, y = position\vers_xy coup
    BgGo\placer x, y
  s = Score\score BgGo.plateau, KOMI
  BgGo\importer aide
  m = s.noir - s.blanc
  -- Point de vue du joueur au trait AVANT le coup : les noirs (camp 1) ont le
  -- signe +, les blancs le signe -.
  (position.joueur == 1) and m or -m

-- Une partie ; rend la liste des |score| releves, et le nombre de demi-coups.
partie = (graine) ->
  BgGo\commencer TAILLE
  valeurs, n = {}, 0
  while n < MAX_DEMI_COUP
    position = AiGo.nouveau {
      taille: BgGo.taille
      plateau: BgGo.plateau
      joueur: BgGo.joueur
      vues: BgGo.vues
      komi: KOMI
    }
    coup = moteur graine + 100 * n
    valeurs[#valeurs + 1] = math.abs marge_du_coup coup, position
    if coup == 0
      BgGo\passer!
    else
      x, y = position\vers_xy coup
      BgGo\placer x, y
    n += 1
    break if BgGo\deux_passes!
  valeurs, n

-- Mediane (fonction moyenne sur les deux valeurs centrales si n pair).
mediane = (liste) ->
  t = [v for v in *liste]
  table.sort t
  n = #t
  return 0 if n == 0
  if n % 2 == 1
    t[floor((n + 1) / 2)]
  else
    (t[floor(n / 2)] + t[floor(n / 2) + 1]) / 2

minimum = (liste) ->
  m = math.huge
  for v in *liste
    m = math.min m, v
  m

maximum = (liste) ->
  m = -math.huge
  for v in *liste
    m = math.max m, v
  m

moyenne = (liste) ->
  t = 0
  for v in *liste
    t += v
  t / #liste

t0 = clock!
toutes, total = {}, 0
for i, graine in ipairs GRAINES
  valeurs, n = partie graine
  total += n
  for v in *valeurs
    toutes[#toutes + 1] = v
  print "partie #{i} (graine #{graine}) : #{n} demi-coups, mediane |score| = #{format '%6.2f', mediane valeurs}"
print ""
print "#{GRAINES[1]}/#{GRAINES[2]}/#{GRAINES[3]}, #{ITERATIONS} simulations par demi-coup, #{total} positions"
print "mediane de |score| (marge chinoise, points, point de vue du joueur au trait) : #{format '%6.2f', mediane toutes}"
print "moyenne : #{format '%6.2f', moyenne toutes}"
print "min / max : #{format '%6.2f', minimum toutes} / #{format '%6.2f', maximum toutes}"
print "duree : #{format '%.1f', clock! - t0} s"
