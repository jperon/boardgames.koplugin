-- test/mesure_verifier_coup.moon
-- Script de mesure HORS suite de tests : compare 50 passes de l'aide visuelle
-- (verifier_coup sur chaque intersection vide) sur un goban 19x19 de milieu de
-- partie, avec l'ancienne verification par copie et la nouvelle en place.
--
-- Compilation et execution (le script n'est pas un test/test_*.moon) :
--   moonc test/mesure_verifier_coup.moon
--   LUA_PATH='./?.lua;;' luajit test/mesure_verifier_coup.lua
require "test.helpers"
Go = require "bg_go"

-- Ancienne implementation : une copie complete du plateau a chaque appel.
verifier_copie = (x, y) ->
  return nil, "hors plateau" unless Go\dans_plateau x, y
  return nil, "occupée" if Go.plateau[y][x] ~= 0
  sauvegarde = Go.plateau
  Go.plateau = Go\copier!
  Go.plateau[y][x] = Go.joueur
  Go\retirer x, y
  _, lib = Go\groupe x, y
  if #lib == 0
    Go.plateau = sauvegarde
    return nil, "suicide"
  deja = Go.vues[Go\cle!]
  Go.plateau = sauvegarde
  return nil, "ko" if deja
  true

verifier_en_place = (x, y) -> Go\verifier_coup x, y

math.randomseed 20261124
Go\commencer 19
coups = 0
while coups < 120
  x = math.random 1, 19
  y = math.random 1, 19
  if Go\verifier_coup x, y
    Go\placer x, y
    coups += 1

vides = {}
for y = 1, 19
  for x = 1, 19
    vides[#vides + 1] = {x, y} if Go.plateau[y][x] == 0

mesurer = (verifier) ->
  debut = os.clock!
  for _ = 1, 50
    for {x, y} in *vides
      verifier x, y
  os.clock! - debut

-- Echauffement du JIT, puis 7 essais en ordre alterne : on rapporte la
-- mediane pour neutraliser les pics de GC et la charge de la machine.
mesurer verifier_copie
mesurer verifier_en_place
temps_copie, temps_place = {}, {}
for essai = 1, 7
  if essai % 2 == 1
    temps_copie[#temps_copie + 1] = mesurer verifier_copie
    temps_place[#temps_place + 1] = mesurer verifier_en_place
  else
    temps_place[#temps_place + 1] = mesurer verifier_en_place
    temps_copie[#temps_copie + 1] = mesurer verifier_copie

table.sort temps_copie
table.sort temps_place
avant = temps_copie[4]
apres = temps_place[4]

print "Position 19x19 : #{coups} pierres, #{#vides} intersections vides"
print "50 passes de l'aide, ancienne version (copie) : #{string.format "%.3f", avant} s (mediane de 7)"
print "50 passes de l'aide, version en place          : #{string.format "%.3f", apres} s (mediane de 7)"
print "Acceleration : #{string.format "%.2f", avant / apres} x"
