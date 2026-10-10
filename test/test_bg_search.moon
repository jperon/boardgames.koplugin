helpers = require "test.helpers"
Recherche = require "bg_search"
Morpion = require "test.jeu_morpion"
results = {}
push = (v) -> results[#results + 1] = v

push helpers.runTest "morpion : prend la victoire en un coup", ->
  j = Morpion.nouveau "XX.OO...."   -- X au trait, gagne en 3
  helpers.assertEqual Recherche.meilleur_coup(j, profondeur: 4, temps: 5000), 3

push helpers.runTest "morpion : bloque la menace adverse", ->
  j = Morpion.nouveau "OO.X..X.."   -- X au trait ; O menace 3 ; X ne gagne pas en un coup
  helpers.assertEqual Recherche.meilleur_coup(j, profondeur: 4, temps: 5000), 3

push helpers.runTest "morpion : partie vide = nulle (score 0 à pleine profondeur)", ->
  j = Morpion.nouveau "........."
  r = Recherche.nouveau j, profondeur: 9, temps: 60000
  fini = false
  while not fini
    fini = r\avancer 50
  helpers.assertEqual r.score, 0

push helpers.runTest "partie terminée : aucun coup, pas d'erreur", ->
  j = Morpion.nouveau "XXXOO...."
  helpers.assertEqual Recherche.meilleur_coup(j, profondeur: 4, temps: 1000), nil

push helpers.runTest "tranches : avancer rend la main avant la fin puis termine", ->
  j = Morpion.nouveau "........."
  r = Recherche.nouveau j, profondeur: 9, temps: 60000
  fini = r\avancer 1
  helpers.assertFalse fini, "doit rendre la main après 1 ms"
  while not fini
    fini = r\avancer 50

push helpers.runTest "niveau 1 : coup toujours légal malgré le bruit", ->
  math.randomseed 7
  for _ = 1, 50
    j = Morpion.nouveau "X...O...."
    c = Recherche.meilleur_coup j, niveau: 1
    helpers.assertEqual j.c[c], 0, "coup illégal #{c}"

os.exit 1 if not helpers.report results
print "All tests passed"
