-- Banc d'essai ai_rithmomachia : nœuds/s et temps d'un coup de niveau 5.
--
-- Usage : LUA_PATH='./?.lua;./test/?.lua;;' luajit test/bench_rithmomachia.lua
-- Positions : la disposition initiale, plus 3 milieux de partie obtenus par
-- 12 demi-coups aléatoires à graine fixe. Les victoires sont désactivées pour
-- que les parties de génération ne s'arrêtent pas avant 12 demi-coups.
import clock from os
import floor from math
Ai = require "ai_rithmomachia"
Recherche = require "bg_search"

initial = ->
  ai = Ai.nouveau!
  ai.victoires = {}
  ai

milieu = (seed, plies=12) ->
  math.randomseed seed
  ai = Ai.nouveau!
  ai.victoires = {}
  for p = 1, plies
    break if ai\fin!
    coups = ai\coups!
    break if #coups == 0
    ai\jouer coups[math.random #coups]
  ai

-- Débit de la génération des coups (le point chaud de la recherche).
debit_coups = (ai, n=300) ->
  t0 = clock!
  for i = 1, n
    ai._ccoups = nil
    ai\coups!
  dt = clock! - t0
  n / (dt + 1e-9)

mesure = (nom, ai) ->
  coups = ai\coups!
  dc = debit_coups ai
  r = Recherche.nouveau ai, niveau: 5
  t0 = clock!
  fini = false
  while not fini
    fini = r\avancer 1e9
  dt = clock! - t0
  nps = r.noeuds / (dt + 1e-9)
  print "#{nom}\tcoups_legaux=#{#coups}\tcoups/s=#{floor dc}\ttemps5=#{floor dt*1000}ms\tnps=#{floor nps}\tnoeuds=#{r.noeuds}\tprof=#{r.profondeur_atteinte}"

print "position\tcoups_legaux\tcoups/s\ttemps5\tnps\tnoeuds\tprof"
mesure "initiale", initial!
mesure "milieu1", milieu 101
mesure "milieu2", milieu 202
mesure "milieu3", milieu 303
