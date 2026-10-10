-- Tests de règles du moteur Latrunculorum (ai_latrunculorum).
-- Source unique : docs/regles/latrunculorum-reference.md (sections entre
-- parenthèses dans le nom de chaque test).
-- L'ancien test différentiel contre latrunculorum.moon est supprimé : il
-- figeait les défauts du module (aucun retrait différé, comptage asymétrique
-- des marques, pièces prises bloquant indéfiniment).
helpers = require "test.helpers"
Latrunculorum = require "ai_latrunculorum"
Recherche = require "bg_search"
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
  helpers.assertEqual j.b[idx(3, 4)], 1, "encercleur restauré actif"
  helpers.assertEqual j.b[idx(4, 4)], 4, "marque (4,4) restaurée"
  helpers.assertEqual j.trait, 2, "trait restauré"

-- ---------------------------------------------------------------------------
-- §1 Phases Ludi : placement, 20 pièces chacune, Blancs d'abord, puis phase 2.
-- ---------------------------------------------------------------------------
push helpers.runTest "latrunculorum : placement initial (Phases Ludi)", ->
  j = Latrunculorum.nouveau!
  helpers.assertEqual j.phase, 1, "phase 1 au départ"
  helpers.assertEqual j.trait, 1, "les Blancs commencent"
  helpers.assertEqual #j\coups!, 64, "64 cases vides à la première pose"
  j\jouer {type: "placement", x: 1, y: 1}
  helpers.assertEqual j.trait, 2, "au tour des Noirs"
  helpers.assertEqual j.b[idx(1, 1)], 1, "pièce blanche posée en (1,1)"
  for n = 2, 40
    j\jouer j\coups![1]
  helpers.assertEqual j.phase, 2, "phase 2 après 40 poses"
  helpers.assertEqual j.trait, 1, "les Blancs entament la phase 2"
  helpers.assertEqual j.pp[1], 20, "20 pièces blanches posées"
  helpers.assertEqual j.pp[2], 20, "20 pièces noires posées"

-- ---------------------------------------------------------------------------
-- §2 Regulae Motionum : capture forcée (un saut capturant existe -> sauts seuls).
-- ---------------------------------------------------------------------------
push helpers.runTest "latrunculorum : capture forcée (Regulae Motionum)", ->
  j = construire {{1, 1, 1}, {7, 7, 1}, {2, 1, 2}, {8, 8, 2}}, 1
  coups = j\coups!
  helpers.assertEqual #coups, 1, "seul le saut capturant est jouable : #{liste_cles coups}"
  c = coups[1]
  helpers.assertEqual c.chemin[1][1], 3, "le saut va en (3,1)"
  helpers.assertEqual #c.prises, 1, "le saut capture (2,1)"

-- ---------------------------------------------------------------------------
-- §3 Regulae Capturae : capture en coin (deux voisines du coin occupées).
-- ---------------------------------------------------------------------------
push helpers.runTest "latrunculorum : capture en coin (Regulae Capturae)", ->
  -- (1,1) blanc en coin ; les Noirs complètent l'encerclement en (1,2).
  j = construire {{1, 1, 1}, {2, 1, 2}, {1, 3, 2}, {8, 8, 2}, {7, 7, 1}}, 2
  c = trouver j\coups!, {1, 3}, {1, 2}
  helpers.assertTrue c != nil, "le simple (1,3)->(1,2) doit être généré : #{liste_cles j\coups!}"
  j\jouer c
  helpers.assertEqual j.b[idx(1, 1)], 3, "le coin (1,1) blanc est marqué (3)"

-- ---------------------------------------------------------------------------
-- §3 Regulae Capturae : un déplacement entre deux ennemis ne capture PAS.
-- ---------------------------------------------------------------------------
push helpers.runTest "latrunculorum : mouvement entre deux ennemis sans capture (Regulae Capturae)", ->
  -- Le Noir (3,3) se déplace en (3,4), entre les blancs (2,4) et (4,4).
  j = construire {{2, 4, 1}, {4, 4, 1}, {3, 3, 2}, {8, 8, 2}, {7, 7, 2}}, 2
  c = trouver j\coups!, {3, 3}, {3, 4}
  helpers.assertTrue c != nil, "le simple (3,3)->(3,4) doit être généré : #{liste_cles j\coups!}"
  j\jouer c
  helpers.assertEqual j.b[idx(3, 4)], 2, "la pièce déplacée reste active (non capturée)"
  helpers.assertEqual #j\pieces_a_retirer!, 0, "aucune capture par ce déplacement"

-- ---------------------------------------------------------------------------
-- §5 Finis Ludi : fin quand un joueur est réduit à une seule pièce.
-- ---------------------------------------------------------------------------
push helpers.runTest "latrunculorum : fin par une seule pièce (Finis Ludi)", ->
  j = construire {{1, 1, 1}, {1, 2, 1}, {8, 8, 2}}, 1
  helpers.assertEqual j\fin!, Latrunculorum.MAT, "2 pièces contre 1 : les Blancs gagnent"
  helpers.assertEqual j\vainqueur!, 1, "vainqueur = Blancs (1)"

-- ---------------------------------------------------------------------------
-- §5 Finis Ludi : nul après `nul_apres` demi-coups consécutifs sans capture.
-- ---------------------------------------------------------------------------
push helpers.runTest "latrunculorum : nul après nul_apres demi-coups (Finis Ludi)", ->
  j = construire {{1, 1, 1}, {8, 1, 1}, {1, 8, 2}, {8, 8, 2}}, 1, {nul_apres: 4}
  joue = (d, a) ->
    for c in *j\coups!
      if c.depart[1] == d[1] and c.depart[2] == d[2] and c.chemin[#c.chemin][1] == a[1] and c.chemin[#c.chemin][2] == a[2]
        j\jouer c
        return
    error "coup #{d[1]},#{d[2]}->#{a[1]},#{a[2]} introuvable"
  joue {1, 1}, {1, 2}
  joue {1, 8}, {1, 7}
  joue {1, 2}, {1, 3}
  joue {1, 7}, {1, 6}
  helpers.assertEqual j.demi_sans_capture, 4, "4 demi-coups sans capture"
  helpers.assertEqual j\fin!, 0, "partie nulle"
  helpers.assertEqual j\raison_fin!, "nul", "raison = nul"

-- ---------------------------------------------------------------------------
-- Aller-retour jouer/annuler sur 100 parties aléatoires, hachage cohérent.
-- ---------------------------------------------------------------------------
push helpers.runTest "latrunculorum : aller-retour jouer/annuler sur 100 parties aléatoires", ->
  math.randomseed 20261010
  etat = (j) -> "#{concat j.b, ","}|#{j.trait}|#{j.phase}|#{j.h1}|#{j.h2}"
  for partie = 1, 100
    j = Latrunculorum.nouveau!
    total = 0
    while j\fin! == nil and total < 400
      coups = j\coups!
      break if #coups == 0
      c = coups[math.random #coups]
      avant = etat j
      j\jouer c
      h1, h2 = j\hachage!
      helpers.assertTrue h1 == j.h1 and h2 == j.h2, "hachage cohérent après jouer (partie #{partie})"
      j\annuler!
      helpers.assertEqual etat(j), avant, "état restauré par annuler (partie #{partie}, coup #{total})"
      j\jouer c
      total += 1
  true

-- ---------------------------------------------------------------------------
-- Force : niveau 5 bat niveau 1 (6 parties, couleurs alternées, graine fixe).
-- ---------------------------------------------------------------------------
POSITION_FORCE = {
  {2, 2, 1}, {2, 4, 1}, {2, 6, 1}, {2, 8, 1}
  {7, 2, 2}, {7, 4, 2}, {7, 6, 2}, {7, 8, 2}
  {1, 3, 1}, {1, 6, 1}, {8, 3, 2}, {8, 6, 2}
  {4, 1, 1}, {5, 1, 1}, {4, 8, 2}, {5, 8, 2}
}

position_force = ->
  j = Latrunculorum.nouveau!
  j.phase = 2
  j.pp = {20, 20}
  for s in *POSITION_FORCE
    j.b[idx(s[1], s[2])] = s[3]
  j.trait = 1
  j\recalculer_hachage!
  j

-- `niveau_noir`/`niveau_blanc` = 0 pour un joueur aléatoire.
jouer_partie = (niveau_blanc, niveau_noir) ->
  j = position_force!
  n = 0
  while true
    f = j\fin!
    if f != nil
      w = (f > 0 and j.trait) or (f < 0 and 3 - j.trait) or 0
      return w, n
    coups = j\coups!
    return 0, n if #coups == 0
    lvl = j.trait == 1 and niveau_blanc or niveau_noir
    c = nil
    if lvl == 0
      c = coups[math.random #coups]
    else
      c = Recherche.meilleur_coup j, {niveau: lvl}
    return nil, n if not c
    j\jouer c
    n += 1
    return "nul", n if n > 300

push helpers.runTest "latrunculorum : force, niveau 5 bat niveau 1 (>= 4/6)", ->
  math.randomseed 20261010
  victoires = 0
  for g = 1, 6
    lb = (g % 2 == 1) and 5 or 1
    ln = (g % 2 == 1) and 1 or 5
    w = jouer_partie lb, ln
    victoires += 1 if (w == 1 and lb == 5) or (w == 2 and ln == 5)
  helpers.assertTrue victoires >= 4, "niveau 5 doit gagner >= 4/6, obtenu #{victoires}"

push helpers.runTest "latrunculorum : force, niveau 3 bat un joueur aléatoire (>= 5/6)", ->
  math.randomseed 20261010
  victoires = 0
  for g = 1, 6
    lb = (g % 2 == 1) and 3 or 0
    ln = (g % 2 == 1) and 0 or 3
    w = jouer_partie lb, ln
    victoires += 1 if (w == 1 and lb == 3) or (w == 2 and ln == 3)
  helpers.assertTrue victoires >= 5, "niveau 3 doit gagner >= 5/6, obtenu #{victoires}"

-- ---------------------------------------------------------------------------
-- Sauvegarde/reprise : exporter!/importer sur 50 parties aleatoires. Apres
-- aller-retour, memes coups legaux, meme fin (et vainqueur, raison), meme
-- hachage, et historique d'annulation identique.
-- ---------------------------------------------------------------------------
push helpers.runTest "latrunculorum : exporter!/importer, aller-retour sur 50 parties aleatoires", ->
  math.randomseed 20261011
  for partie = 1, 50
    j = Latrunculorum.nouveau!
    cible = math.random 1, 20
    n = 0
    while n < cible and j\fin! == nil
      coups = j\coups!
      break if #coups == 0
      j\jouer coups[math.random #coups]
      n += 1
    texte = j\exporter!
    j2 = Latrunculorum.importer texte
    helpers.assertEqual liste_cles(j2\coups!), liste_cles(j\coups!), "memes coups legaux (partie #{partie})"
    helpers.assertEqual j2\fin!, j\fin!, "meme fin! (partie #{partie})"
    helpers.assertEqual j2\vainqueur!, j\vainqueur!, "meme vainqueur (partie #{partie})"
    helpers.assertEqual j2\raison_fin!, j\raison_fin!, "meme raison de fin (partie #{partie})"
    h1, h2 = j2\hachage!
    helpers.assertEqual "#{h1},#{h2}", "#{j.h1},#{j.h2}", "meme hachage (partie #{partie})"
    if #j.pile > 0
      j\annuler!
      j2\annuler!
      helpers.assertEqual "#{j.h1},#{j.h2}", "#{j2.h1},#{j2.h2}", "annuler (partie #{partie})"
      helpers.assertEqual liste_cles(j2\coups!), liste_cles(j\coups!), "coups apres annuler (partie #{partie})"

os.exit 1 if not helpers.report results
print "All tests passed"
