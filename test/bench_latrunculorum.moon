-- Mesure hors suite : performance de la recherche Latrunculorum.
--   luajit test/bench_latrunculorum.lua       (après compilation des .moon)
-- Cinq positions de phase 2, issues de parties aléatoires à graine fixe.
-- Recherche à profondeur FIXE, sans bruit ni limite de temps : on mesure le
-- temps écoulé, les nœuds visités et les nœuds/s, ainsi que le meilleur coup
-- (sa clé doit rester IDENTIQUE d'une optimisation à l'autre).
import clock from os
import concat from table

Latrunculorum = require "ai_latrunculorum"
Recherche = require "bg_search"

idx = (x, y) -> (y - 1) * 8 + x

cle_coup = (c) ->
  unless c
    return "nil"
  if c.type == "placement" or c.type == "retrait"
    return "#{c.type} #{c.x},#{c.y}"
  parts = {"#{c.depart[1]},#{c.depart[2]}"}
  for s in *c.chemin
    parts[#parts + 1] = "#{s[1]},#{s[2]}"
  concat parts, ">"

-- Partie aléatoire reproductible : 40 poses puis un nombre fixe de coups de
-- phase 2. Les graines sont choisies pour donner cinq positions distinctes.
position_aleatoire = (graine, apres_pose) ->
  math.randomseed graine
  j = Latrunculorum.nouveau!
  joues = 0
  while j\fin! == nil and joues < 40
    coups = j\coups!
    break if #coups == 0
    j\jouer coups[math.random #coups]
    joues += 1
  for n = 1, apres_pose
    break if j\fin! != nil
    coups = j\coups!
    break if #coups == 0
    j\jouer coups[math.random #coups]
  j

PROFONDEUR = 3
GRAINES = {20261124, 20261125, 20261126, 20261127, 20261128}

print "Latrunculorum — recherche à profondeur #{PROFONDEUR}, 5 positions"
temps_total, noeuds_total = 0, 0
for k = 1, #GRAINES
  graine = GRAINES[k]
  j = position_aleatoire graine, 12
  r = Recherche.nouveau j, {
    profondeur: PROFONDEUR
    temps: 1e12
    bruit: 0
    horloge: -> clock! * 1000
  }
  debut = clock!
  while true
    fini = r\avancer 1e9
    break if fini
  duree = clock! - debut
  temps_total += duree
  noeuds_total += r.noeuds
  print "  position #{k} (graine #{graine}) : #{("%.3f")\format duree} s, #{r.noeuds} noeuds, #{("%.0f")\format(r.noeuds / duree)} noeuds/s, meilleur #{cle_coup r.meilleur}, score #{r.score}, profondeur #{r.profondeur_atteinte}"
print "TOTAL : #{("%.3f")\format temps_total} s, #{noeuds_total} noeuds, #{("%.0f")\format(noeuds_total / temps_total)} noeuds/s"
