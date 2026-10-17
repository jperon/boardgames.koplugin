helpers = require "test.helpers"
Recherche = require "bg_search"
Morpion = require "test.jeu_morpion"
CheckersEngine = require "bg_checkers"
AiCheckers = require "ai_checkers"
results = {}
push = (v) -> results[#results + 1] = v
import sort from table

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

-- ===========================================================================
-- scores_racine : un score par coup légal, à profondeur fixe (analyse)
-- ===========================================================================
-- Nombre de scores = nombre de coups légaux, et la position est rendue
-- INTACTE (jouer/annuler équilibrés comme dans la recherche normale).
push helpers.runTest "scores_racine : un score par coup légal, position intacte", ->
  j = Morpion.nouveau "X...O...."
  avant = {}
  for i = 1, 9
    avant[i] = j.c[i]
  scores = Recherche.scores_racine j, profondeur: 3
  helpers.assertEqual #scores, #j\coups!, "un score par coup légal"
  vus = {}
  for s in *scores
    helpers.assertFalse vus[s.coup], "coup dupliqué"
    vus[s.coup] = true
    helpers.assertTrue type(s.score) == "number", "score numérique"
  for i = 1, 9
    helpers.assertEqual j.c[i], avant[i], "case #{i} inchangée"

-- Le coup de plus haut score est celui que la recherche normale retient à
-- profondeur identique.
push helpers.runTest "scores_racine : le meilleur vaut meilleur_coup à profondeur égale", ->
  positions = {
    "X...O...."
    "XX.OO...."
    "XOX.OO.X."
    "..OXX.XO."
    "OO.X..X.."
  }
  for cases in *positions
    j1 = Morpion.nouveau cases
    j2 = Morpion.nouveau cases
    scores = Recherche.scores_racine j1, profondeur: 4
    meilleur, meilleur_score = nil, nil
    for s in *scores
      if meilleur == nil or s.score > meilleur_score
        meilleur, meilleur_score = s.coup, s.score
    attendu = Recherche.meilleur_coup j2, profondeur: 4, temps: 5000
    helpers.assertEqual meilleur, attendu, "position #{cases}"

-- Par tranches : scores_racine n'a pas de boucle infinie et rend la main
-- avant la fin sur une position lourde.
push helpers.runTest "scores_racine : rendu par tranches", ->
  j = Morpion.nouveau "........."
  r = Recherche.scores_nouveau j, profondeur: 12
  fini = r\avancer_scores 1
  helpers.assertFalse fini, "doit rendre la main après 1 ms"
  fini = false
  scores = nil
  while not fini
    fini, scores = r\avancer_scores 50
  helpers.assertEqual #scores, 9, "les 9 cases vides sont scores"

-- ===========================================================================
-- Élagage à la racine (opts.elaguer) : le meilleur et le deuxième meilleur
-- score, et l'INDICE du meilleur (tri décroissant stable, égalité = premier
-- coup généré), doivent être identiques à la version en fenêtre pleine.
-- Trois positions d'une partie de dames 8x8 à graine fixe.
-- ===========================================================================
top2 = (scores) ->
  t = {}
  for i, s in ipairs scores
    t[i] = {score: s.score, i: i, coup: s.coup}
  sort t, (a, b) -> if a.score != b.score then a.score > b.score else a.i < b.i
  t[1], t[2]

push helpers.runTest "scores_racine elaguer : même meilleur, même deuxième, même indice", ->
  math.randomseed 2026
  proto = AiCheckers.depuis_jeu CheckersEngine board_size: 8
  joues = {}
  for _ = 1, 6
    l = proto\coups!
    break if #l == 0
    c = l[math.random #l]
    joues[#joues + 1] = c
    proto\jouer c
  for p = 0, 3
    ref = AiCheckers.depuis_jeu CheckersEngine board_size: 8
    for k = 1, p
      ref\jouer joues[k]
    opt = AiCheckers.depuis_jeu CheckersEngine board_size: 8
    for k = 1, p
      opt\jouer joues[k]
    a1, a2 = top2 Recherche.scores_racine ref, profondeur: 4
    b1, b2 = top2 Recherche.scores_racine opt, profondeur: 4, elaguer: true
    helpers.assertTrue a1 != nil and b1 != nil, "position #{p} : un coup au moins"
    helpers.assertEqual b1.score, a1.score, "position #{p} : meilleur"
    helpers.assertEqual b1.i, a1.i, "position #{p} : indice du meilleur"
    if a2
      helpers.assertEqual b2.score, a2.score, "position #{p} : deuxième"

os.exit 1 if not helpers.report results
print "All tests passed"
