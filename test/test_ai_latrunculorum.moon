-- Tests de règles du moteur Latrunculorum (ai_latrunculorum).
-- Source unique : docs/regles/latrunculorum-reference.md (sections entre
-- parenthèses dans le nom de chaque test).
-- L'ancien test différentiel contre latrunculorum.moon est supprimé : il
-- figeait les défauts du module (aucun retrait différé, comptage asymétrique
-- des marques, pièces prises bloquant indéfiniment).
helpers = require "test.helpers"
Latrunculorum = require "ai_latrunculorum"
import concat from table

results = {}
push = (v) -> results[#results + 1] = v

idx = (x, y) -> (y - 1) * 8 + x

-- Position construite à la main : phase 2, 20 pièces déjà posées de part et
-- d'autre, aucun marqueur initial (sauf indication). codes : 1 blanc actif,
-- 2 noir actif, 3 blanc marqué, 4 noir marqué.
construire = (specs, trait, opts) ->
  j = Latrunculorum.nouveau opts
  j.phase = 2
  j.pp = {20, 20}
  for s in *specs
    j.b[idx(s[1], s[2])] = s[3]
  j.trait = trait
  j\recalculer_hachage!
  j

-- Cherche un tour complet allant de `depart` à `derniere` (case finale).
trouver = (coups, depart, derniere) ->
  for c in *coups
    if c.type == "tour" and c.depart[1] == depart[1] and c.depart[2] == depart[2]
      last = c.chemin[#c.chemin]
      if last[1] == derniere[1] and last[2] == derniere[2]
        return c
  nil

cle_coup = (c) ->
  if c.type == "placement"
    "p#{c.x},#{c.y}"
  else
    parts = {"#{c.depart[1]},#{c.depart[2]}"}
    for s in *c.chemin
      parts[#parts + 1] = "#{s[1]},#{s[2]}"
    pr = {}
    for p in *c.prises
      pr[#pr + 1] = "#{p[1]},#{p[2]}"
    "#{concat parts, ">"}|#{concat pr, ","}"

liste_cles = (coups) -> concat [cle_coup(c) for c in *coups], " ; "

-- ---------------------------------------------------------------------------
-- §4 Figurinae Captae Immobiles : marquage + immobilité pendant l'enchaînement.
-- « une pièce marquée n'est plus mobile, ne peut ni capturer, ni encercler, ni
--   être sautée de nouveau » (reference §4.2).
-- ---------------------------------------------------------------------------
push helpers.runTest "latrunculorum : pièce marquée immobile et non sautable pendant l'enchaînement (Figurinae Captae Immobiles)", ->
  -- Blanc (1,1) saute (2,1) puis (4,1) : si la pièce marquée en (2,1) pouvait
  -- être resautée, l'enchaînement ferait l'aller-retour (1,1)-(3,1) à l'infini.
  j = construire {{1, 1, 1}, {7, 7, 1}, {2, 1, 2}, {4, 1, 2}, {8, 8, 2}}, 1
  coups = j\coups!
  helpers.assertEqual #coups, 2, "2 enchaînements attendus, #{#coups} générés : #{liste_cles coups}"
  for c in *coups
    for s in *c.chemin
      helpers.assertFalse s[1] == 1 and s[2] == 1, "retour sur la case de départ interdit : #{cle_coup c}"
  c = trouver coups, {1, 1}, {3, 1}
  helpers.assertTrue c != nil, "le premier saut doit être généré : #{liste_cles coups}"
  helpers.assertEqual #c.prises, 1, "le saut (1,1)-(3,1) capture (2,1)"
  j\jouer c
  helpers.assertEqual j.b[idx(2, 1)], 4, "la pièce noire (2,1) doit être marquée (4)"
  -- immobilité : aucune pièce marquée n'est un départ de tour pour le trait 2
  for t in *j\coups!
    helpers.assertFalse t.depart[1] == 2 and t.depart[2] == 1, "la pièce marquée (2,1) ne peut pas partir"
  -- la marque empêche aussi la case d'être resautée : il ne reste qu'un
  -- enchaînement, pas d'aller-retour (1,1)-(3,1).
  helpers.assertEqual #j\coups!, 1, "le coup du joueur 2 doit être unique : #{liste_cles j\coups!}"

-- ---------------------------------------------------------------------------
-- §4 Remotio Figurinarum Captarum : retrait différé au tour suivant.
-- « Au début du tour de B, avant tout coup, B retire ses pièces marquées » ;
-- « les pièces marquées du joueur au trait sont traitées comme des cases vides
--   pour générer ses coups » ; « le coup de B les retire (annulable) ».
-- ---------------------------------------------------------------------------
push helpers.runTest "latrunculorum : retrait au tour suivant (Remotio Figurinarum Captarum)", ->
  j = construire {{1, 1, 1}, {7, 7, 1}, {2, 1, 2}, {2, 2, 2}, {8, 8, 2}}, 1
  c = trouver j\coups!, {1, 1}, {3, 1}
  helpers.assertTrue c != nil, "le saut (1,1)->(3,1) doit être généré : #{liste_cles j\coups!}"
  j\jouer c
  helpers.assertEqual j.trait, 2, "trait du joueur 2 après le saut"
  helpers.assertEqual j.b[idx(2, 1)], 4, "pièce noire marquée (4) mais encore sur le plateau"
  a_retirer = j\pieces_a_retirer!
  helpers.assertEqual #a_retirer, 1, "une pièce à retirer pour le trait"
  helpers.assertEqual a_retirer[1][1], 2, "x de la pièce à retirer"
  helpers.assertEqual a_retirer[1][2], 1, "y de la pièce à retirer"
  tours = j\coups!
  trouve = false
  pour_depart = false
  for t in *tours
    pour_depart = true if t.depart[1] == 2 and t.depart[2] == 1
    if t.depart[1] == 2 and t.depart[2] == 2 and t.chemin[1][1] == 2 and t.chemin[1][2] == 1
      trouve = true
  helpers.assertTrue trouve, "case marquée traitée comme vide : (2,2)->(2,1) attendu : #{liste_cles tours}"
  helpers.assertFalse pour_depart, "aucune pièce marquée comme départ : #{liste_cles tours}"
  -- le coup du trait retire physiquement ses marques
  depart = nil
  for t in *tours
    depart = t if t.depart[1] == 8 and t.depart[2] == 8
  helpers.assertTrue depart != nil, "coup (8,8) attendu : #{liste_cles tours}"
  j\jouer depart
  helpers.assertEqual j.b[idx(2, 1)], 0, "marque retirée par le coup du joueur 2"
  helpers.assertEqual #j\pieces_a_retirer!, 0, "plus rien à retirer"
  j\annuler!
  helpers.assertEqual j.b[idx(2, 1)], 4, "marque restaurée par annuler"
  helpers.assertEqual j.trait, 2, "trait restauré par annuler"

-- ---------------------------------------------------------------------------
-- §3 Liberatio e Cinctura per Capturam Alterius : si une des pièces qui
-- encerclaient est capturée, la pièce encerclée est libre.
-- ---------------------------------------------------------------------------
push helpers.runTest "latrunculorum : libération quand un encercleur est capturé (Liberatio e Cinctura per Capturam Alterius)", ->
  -- (4,4) noir est marqué : encerclé horizontalement par les blancs (3,4) et
  -- (5,4). Les Noirs au trait sautent (3,3)->(3,5) en capturant l'encercleur
  -- (3,4) : (4,4) doit être libéré, donc survivre au retrait de son tour.
  j = construire {{3, 3, 2}, {8, 8, 2}, {4, 4, 4}, {3, 4, 1}, {5, 4, 1}, {7, 7, 1}}, 2
  c = trouver j\coups!, {3, 3}, {3, 5}
  helpers.assertTrue c != nil, "le saut (3,3)->(3,5) doit être généré : #{liste_cles j\coups!}"
  j\jouer c
  helpers.assertEqual j.b[idx(3, 4)], 3, "l'encercleur blanc (3,4) est marqué (3)"
  helpers.assertEqual j.b[idx(4, 4)], 2, "le noir (4,4) est libéré (à nouveau actif)"
  helpers.assertEqual j.trait, 1, "trait du joueur 1"
  j\annuler!
  helpers.assertEqual j.b[idx(3, 4)], 2, "encercleur restauré actif"
  helpers.assertEqual j.b[idx(4, 4)], 4, "marque (4,4) restaurée"
  helpers.assertEqual j.trait, 2, "trait restauré"

os.exit 1 if not helpers.report results
print "All tests passed"
