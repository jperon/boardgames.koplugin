-- Banc d'essai othello : nœuds/s de bg_search, oracle (ancien adaptateur,
-- test.ai_othello_ref) contre nouvel adaptateur bitboards (ai_othello).
--
-- Usage : LUA_PATH='./?.lua;;' luajit test/bench_othello.lua [profondeur]
-- 6 positions de milieu de partie à graine fixe (40 demi-coups aléatoires).
import clock from os
import floor from math
import getenv from os
Nouveau = require "ai_othello"
Oracle = require "test.ai_othello_ref"
Othello = require "bg_othello"
Recherche = require "bg_search"

PROF = tonumber(getenv("BENCH_PROF")) or 5
REPS = 5

-- Plateau 8x8 reconstruit depuis l'état plat de l'adaptateur oracle.
plateau_de = (j) ->
  [ [j.c[(y - 1) * 8 + x] for x = 1, 8] for y = 1, 8 ]

-- Position de milieu de partie : 40 demi-coups aléatoires (graine fixe).
milieu = (seed, plies=40) ->
  ref = setmetatable({}, {__index: Othello})
  ref\commencer!
  math.randomseed seed
  j = Oracle.depuis_plateau ref.plateau, ref.joueur
  for _ = 1, plies
    coups = j\coups!
    break if #coups == 0
    j\jouer coups[math.random #coups]
  {plateau: plateau_de(j), trait: j.trait}

-- Débit de génération des coups (point chaud).
debit_coups = (Ad, pos, n=500) ->
  jeu = Ad.depuis_plateau pos.plateau, pos.trait
  t0 = clock!
  for _ = 1, n
    jeu.ch1 = nil
    jeu\coups!
  n / ((clock! - t0) + 1e-9)

mesure = (Ad, pos) ->
  best = nil
  for rep = 1, REPS
    jeu = Ad.depuis_plateau pos.plateau, pos.trait
    coups = jeu\coups!
    r = Recherche.nouveau jeu, profondeur: PROF, temps: 1e9, bruit: 0
    collectgarbage "collect"
    t0 = clock!
    fini = false
    while not fini
      fini = r\avancer 1e9
    dt = clock! - t0
    if not best or dt < best.dt
      best = {}
      best.nps = r.noeuds / (dt + 1e-9)
      best.noeuds = r.noeuds
      best.dt = dt
      best.coups = #coups
      best.prof = r.profondeur_atteinte
  best.dc = debit_coups Ad, pos
  best

-- Préchauffage JIT (recherche courte sur les deux adaptateurs).
seeds = {101, 202, 303, 404, 505, 606}
positions = [milieu s for s in *seeds]
for Ad in *{Oracle, Nouveau}
  jeu = Ad.depuis_plateau positions[1].plateau, positions[1].trait
  r = Recherche.nouveau jeu, profondeur: 3, temps: 1e9, bruit: 0
  fini = false
  while not fini
    fini = r\avancer 1e9

print "jeu\tcoups\toracle_nps\tnouveau_nps\tratio\toracle_noeuds\tnouveau_noeuds"
sn, so, nc, oc = 0, 0, 0, 0
for i, pos in ipairs positions
  o = mesure Oracle, pos
  n = mesure Nouveau, pos
  sn += n.nps
  so += o.nps
  nc += n.noeuds
  oc += o.noeuds
  print "#{i}\t#{n.coups}\t#{floor o.nps}\t#{floor n.nps}\t#{floor(n.nps / (o.nps + 1e-9) * 100) / 100}\t#{o.noeuds}\t#{n.noeuds}"

print "total\t\t#{floor so / #positions}\t#{floor sn / #positions}\t#{floor(sn / (so + 1e-9) * 100) / 100}"
print "coups/s oracle #{floor debit_coups(Oracle, positions[1])}  nouveau #{floor debit_coups(Nouveau, positions[1])}"
print "profondeur #{PROF}, nœuds cumulés oracle #{oc}, nouveau #{nc}"
