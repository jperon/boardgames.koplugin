helpers = require "test.helpers"
jeu = require "bg_echecs"

seen = {}
for n=0,959
  p = jeu\generer_position_960 n
  helpers.assertTrue #p == 8, "longueur #{n}"
  seen[p] = true
c = 0
for k, v in pairs seen
  c += 1
helpers.assertEqual c, 960, "positions distinctes"

helpers.assertEqual jeu\generer_position_960(518), "RNBQKBNR", "n=518 classique"

print "chess960 OK"
