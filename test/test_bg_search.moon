helpers = require "test.helpers"
Recherche = require "bg_search"
Morpion = require "test.jeu_morpion"
CheckersEngine = require "bg_checkers"
AiCheckers = require "ai_checkers"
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

-- Plafond des niveaux 9 et 10 : en temps réel, 2 s / 3 s de réflexion
-- suffisent sur une liseuse (au lieu de 3 s / 5 s).
push helpers.runTest "niveaux 9 et 10 plafonnés à 2000/3000 ms", ->
  helpers.assertEqual Recherche.NIVEAUX[9].temps, 2000, "niveau 9"
  helpers.assertEqual Recherche.NIVEAUX[10].temps, 3000, "niveau 10"

-- Horloge injectée (factice) : chaque lecture avance de 10 ms. Avec un
-- budget nul la recherche doit s'arrêter presque tout de suite (l'échéance
-- est atteinte dès la première lecture qui suit un coup mémorisé), preuve
-- que les mesures passent bien par l'horloge fournie.
push helpers.runTest "horloge factice : un budget nul borne la recherche", ->
  n = 0
  horloge = ->
    n += 1
    n * 10
  j = Morpion.nouveau "........."
  r = Recherche.nouveau j, profondeur: 64, temps: 0, horloge: horloge
  fini = false
  garde = 0
  while not fini and garde < 1000
    fini = r\avancer 1000
    garde += 1
  helpers.assertTrue fini, "la recherche doit finir"
  helpers.assertTrue r.debut != nil, "le début a été mesuré par l'horloge"
  helpers.assertTrue n < 200, "budget nul : arrêt rapide (n=#{n})"

-- Avec une horloge murale (os.clock, temps processeur serré ici), l'échéance
-- borne le temps réel : sur une position lourde (dames), la recherche rend la
-- main dans le budget majoré d'une tranche.
push helpers.runTest "horloge murale : l'échéance borne le temps réel", ->
  horloge = -> os.clock! * 1000
  eng = CheckersEngine board_size: 10
  ai = AiCheckers.depuis_jeu eng
  r = Recherche.nouveau ai, profondeur: 64, temps: 100, horloge: horloge
  t0 = horloge!
  fini = false
  while not fini
    fini = r\avancer 10
  ecoule = horloge! - t0
  helpers.assertTrue ecoule <= 100 + 100, "temps réel #{ecoule} ms <= budget + marge"

os.exit 1 if not helpers.report results
print "All tests passed"
