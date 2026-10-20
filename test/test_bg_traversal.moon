-- test_bg_traversal.moon
-- Tests du sous-lot 1a : le cœur des règles dans `bg_traversal.moon`
-- (spec docs/superpowers/specs/2026-10-20-traversal-design.md §1–§3).
-- Hors périmètre : fin de partie, répétition, journal/export/import,
-- générateur, hachage, évaluation.
helpers = require "test.helpers"
Traversal = require "bg_traversal"
import concat from table

results = {}
push = (v) -> results[#results + 1] = v

-- Hauteurs : grille 10x10 remplie de `h` (hauteurs[y][x]).
plat = (h=0) ->
  [[h for x = 1, 10] for y = 1, 10]

-- Retrouve un coup exact (genre optionnel) dans une liste de coups.
trouver = (coups, x1, y1, x2, y2, genre) ->
  for c in *coups
    if c.x1 == x1 and c.y1 == y1 and c.x2 == x2 and c.y2 == y2
      if genre == nil or c.genre == genre
        return c
  nil

-- Coups d'une pièce de départ vers une destination, tout genre confondu.
coups_vers = (coups, x1, y1, x2, y2) ->
  trouves = {}
  for c in *coups
    if c.x1 == x1 and c.y1 == y1 and c.x2 == x2 and c.y2 == y2
      trouves[#trouves + 1] = c
  trouves

-- Colonnes des sorties proposées pour la pièce en (x1, y1).
colonnes_sortie = (coups, x1, y1) ->
  cols = {}
  for c in *coups
    if c.x1 == x1 and c.y1 == y1 and c.genre == "sortie"
      cols[#cols + 1] = c.x2
  cols

-- Sérialisation complète (hors pile) : hauteurs, pièces, trait, scores, sorties.
serialiser = (jeu) ->
  parts = {"trait:#{jeu\joueur!}", "scores:#{jeu\score 1},#{jeu\score 2}"}
  for y = 1, 10
    for x = 1, 10
      parts[#parts + 1] = "h#{jeu\hauteur x, y}"
      p = jeu\piece x, y
      if p
        parts[#parts + 1] = "#{x},#{y}:#{p.type}/#{p.camp}"
  for s in *jeu\sorties!
    parts[#parts + 1] = "sortie:#{s.camp}/#{s.type}"
  concat parts, ";"

-- RNG déterministe (LCG) pour le test jouer/annuler.
graine_rng = 20261020
aleatoire = (n) ->
  graine_rng = (graine_rng * 1103515245 + 12345) % 2147483648
  (graine_rng % n) + 1

-- (1) Disposition de départ exacte des 12 pièces.
push helpers.runTest "traversal : disposition de depart exacte des 12 pieces", ->
  jeu = Traversal.depuis_hauteurs plat!
  helpers.assertEqual jeu\joueur!, 1, "le camp 1 commence"
  ordre = {"sentinelle", "avant_garde", "explorateur", "explorateur", "avant_garde", "sentinelle"}
  for i, col in ipairs {3, 4, 5, 6, 7, 8}
    p1 = jeu\piece col, 10
    helpers.assertTrue p1 != nil, "piece du camp 1 en #{col},10"
    helpers.assertEqual p1.type, ordre[i], "type en #{col},10"
    helpers.assertEqual p1.camp, 1, "camp en #{col},10"
    p2 = jeu\piece col, 1
    helpers.assertTrue p2 != nil, "piece du camp 2 en #{col},1"
    helpers.assertEqual p2.type, ordre[i], "type en #{col},1"
    helpers.assertEqual p2.camp, 2, "camp en #{col},1"
  n = 0
  for y = 1, 10
    for x = 1, 10
      n += 1 if jeu\piece(x, y) != nil
  helpers.assertEqual n, 12, "exactement 12 pieces"
  helpers.assertEqual jeu\score(1), 0, "score initial camp 1"
  helpers.assertEqual jeu\score(2), 0, "score initial camp 2"
  helpers.assertEqual #jeu\sorties!, 0, "aucune sortie initiale"

-- (2) Coût : monter 2 = 3 et descendre 2 = 3.
push helpers.runTest "traversal : cout monter 2 = 3 et descendre 2 = 3", ->
  H = plat!
  H[5][5] = 0
  H[6][5] = 2
  jeu = Traversal.vide H, 1
  helpers.assertEqual jeu\cout(5, 5, 5, 6), 3, "monter de 2 coute 3"
  helpers.assertEqual jeu\cout(5, 6, 5, 5), 3, "descendre de 2 coute 3"
  helpers.assertEqual jeu\cout(1, 1, 1, 2), 1, "plat coute 1"

-- (3) Atteignabilité sur relief : case à coût 5 atteinte par l'explorateur,
-- pas par l'avant-garde.
push helpers.runTest "traversal : case a cout 5 atteinte par l'explorateur, pas l'avant-garde", ->
  H = plat 16
  H[5][5] = 0
  H[6][5] = 2
  H[7][5] = 2
  H[8][5] = 2
  e = Traversal.vide H, 1
  e\poser 5, 5, "explorateur", 1
  helpers.assertTrue trouver(e\coups!, 5, 5, 5, 8, "pas") != nil,
    "l'explorateur (mouvement 5) atteint la case a cout 5"
  a = Traversal.vide H, 1
  a\poser 5, 5, "avant_garde", 1
  helpers.assertTrue trouver(a\coups!, 5, 5, 5, 8) == nil,
    "l'avant-garde (mouvement 4) n'atteint pas la case a cout 5"
  helpers.assertTrue trouver(a\coups!, 5, 5, 5, 7, "pas") != nil,
    "l'avant-garde atteint la case a cout 4"

-- (4) Pas de traversée de pièce amie ni ennemie.
push helpers.runTest "traversal : pas de traversee de piece amie ni ennemie", ->
  jeu = Traversal.vide plat!, 1
  jeu\poser 5, 5, "sentinelle", 1
  jeu\poser 5, 6, "avant_garde", 1
  jeu\poser 5, 7, "explorateur", 2
  coups = jeu\coups!
  helpers.assertTrue trouver(coups, 5, 5, 5, 6) == nil, "jamais sur une piece amie"
  helpers.assertTrue trouver(coups, 5, 5, 5, 7) == nil, "jamais par-dessus une piece amie"
  jeu2 = Traversal.vide plat!, 1
  jeu2\poser 5, 5, "sentinelle", 1
  jeu2\poser 5, 6, "explorateur", 2
  coups2 = jeu2\coups!
  helpers.assertTrue trouver(coups2, 5, 5, 5, 6, "attaque") != nil, "l'ennemi adjacent est attaquable"
  helpers.assertTrue trouver(coups2, 5, 5, 5, 7) == nil, "jamais par-dessus une piece ennemie"

-- (5) La case de départ n'est jamais une destination.
push helpers.runTest "traversal : depart jamais destination", ->
  jeu = Traversal.vide plat!, 1
  jeu\poser 5, 5, "explorateur", 1
  for c in *jeu\coups!
    helpers.assertFalse c.x1 == c.x2 and c.y1 == c.y2,
      "destination #{c.x2},#{c.y2} confondue avec le depart"

-- (6) Attaque à distance 3 sans adjacence initiale.
push helpers.runTest "traversal : attaque a distance 3 sans adjacence initiale", ->
  jeu = Traversal.vide plat!, 1
  jeu\poser 5, 5, "sentinelle", 1
  jeu\poser 5, 8, "explorateur", 2
  c = trouver jeu\coups!, 5, 5, 5, 8, "attaque"
  helpers.assertTrue c != nil, "attaque proposee a distance 3 (cout 3 <= mouvement 3)"
  helpers.assertEqual c.force_att, 3, "force d'attaque"
  helpers.assertEqual c.force_def, 1, "force de defense"

-- (7) Modificateur de hauteur +1, −1, 0.
push helpers.runTest "traversal : modificateur de hauteur +1, -1, 0", ->
  H = plat!
  H[5][5] = 5
  H[6][5] = 3
  jeu = Traversal.vide H, 1
  jeu\poser 5, 5, "sentinelle", 1
  jeu\poser 5, 6, "sentinelle", 2
  c = trouver jeu\coups!, 5, 5, 5, 6, "attaque"
  helpers.assertTrue c != nil, "attaque proposee en position haute"
  helpers.assertEqual c.force_att, 4, "3 + 1 (plus haut)"
  H2 = plat!
  H2[5][5] = 3
  H2[6][5] = 5
  jeu2 = Traversal.vide H2, 1
  jeu2\poser 5, 5, "sentinelle", 1
  jeu2\poser 5, 6, "sentinelle", 2
  helpers.assertTrue trouver(jeu2\coups!, 5, 5, 5, 6) == nil,
    "pas d'attaque en position basse (2 < 3)"
  jeu3 = Traversal.vide plat!, 1
  jeu3\poser 5, 5, "sentinelle", 1
  jeu3\poser 5, 6, "sentinelle", 2
  c3 = trouver jeu3\coups!, 5, 5, 5, 6, "attaque"
  helpers.assertTrue c3 != nil, "attaque proposee a hauteur egale"
  helpers.assertEqual c3.force_att, 3, "3 + 0 (hauteur egale)"

-- (8) Allié adjacent à la cible ajoute sa force, attaquant exclu.
push helpers.runTest "traversal : allie adjacent a la cible ajoute sa force, attaquant exclu", ->
  jeu = Traversal.vide plat!, 1
  jeu\poser 5, 5, "sentinelle", 1
  jeu\poser 5, 6, "sentinelle", 2
  jeu\poser 4, 6, "avant_garde", 1
  c = trouver jeu\coups!, 5, 5, 5, 6, "attaque"
  helpers.assertTrue c != nil, "attaque proposee avec renfort"
  helpers.assertEqual c.force_att, 5, "3 (base) + 2 (allie en 4,6), attaquant en 5,5 exclu"
  helpers.assertEqual c.force_def, 3, "defense sans renfort"

-- (9) Renfort du défenseur.
push helpers.runTest "traversal : renfort du defenseur", ->
  jeu = Traversal.vide plat!, 1
  jeu\poser 5, 5, "sentinelle", 1
  jeu\poser 5, 6, "explorateur", 2
  jeu\poser 4, 6, "sentinelle", 2
  jeu\poser 6, 6, "avant_garde", 2
  c = trouver jeu\coups!, 5, 5, 5, 6, "attaque"
  helpers.assertTrue c != nil, "attaque proposee a egalite 3 contre 3"
  helpers.assertEqual c.force_def, 3, "1 (base) + 2 renforts"
  jeu2 = Traversal.vide plat!, 1
  jeu2\poser 5, 5, "sentinelle", 1
  jeu2\poser 5, 6, "explorateur", 2
  jeu2\poser 4, 6, "sentinelle", 2
  jeu2\poser 6, 6, "avant_garde", 2
  jeu2\poser 5, 7, "sentinelle", 2
  helpers.assertTrue trouver(jeu2\coups!, 5, 5, 5, 6) == nil,
    "pas d'attaque contre 1 + 3 renforts (3 < 4)"

-- (10) Bonus avant-garde à coût minimal 4, absent à coût 3.
push helpers.runTest "traversal : bonus avant-garde a cout 4, absent a cout 3", ->
  jeu = Traversal.vide plat!, 1
  jeu\poser 5, 5, "avant_garde", 1
  jeu\poser 5, 9, "sentinelle", 2
  c = trouver jeu\coups!, 5, 5, 5, 9, "attaque"
  helpers.assertTrue c != nil, "attaque proposee a cout minimal 4"
  helpers.assertEqual c.force_att, 3, "2 (base) + 1 (charge a cout 4)"
  jeu2 = Traversal.vide plat!, 1
  jeu2\poser 5, 5, "avant_garde", 1
  jeu2\poser 5, 8, "sentinelle", 2
  helpers.assertTrue trouver(jeu2\coups!, 5, 5, 5, 8) == nil,
    "pas d'attaque a cout 3 sans bonus (2 < 3)"
  jeu3 = Traversal.vide plat!, 1
  jeu3\poser 5, 5, "avant_garde", 1
  jeu3\poser 5, 8, "explorateur", 2
  helpers.assertTrue trouver(jeu3\coups!, 5, 5, 5, 8, "attaque") != nil,
    "geometrie equivalente : l'attaque a cout 3 passe contre defense 1"

-- (11) Attaque perdante absente de coups!.
push helpers.runTest "traversal : attaque perdante absente de coups!", ->
  jeu = Traversal.vide plat!, 1
  jeu\poser 5, 5, "explorateur", 1
  jeu\poser 5, 6, "sentinelle", 2
  helpers.assertTrue trouver(jeu\coups!, 5, 5, 5, 6) == nil,
    "1 contre 3 : attaque perdante jamais proposee"

-- (12) Égalité = attaque proposée.
push helpers.runTest "traversal : egalite = attaque proposee", ->
  jeu = Traversal.vide plat!, 1
  jeu\poser 5, 5, "sentinelle", 1
  jeu\poser 5, 6, "sentinelle", 2
  helpers.assertTrue trouver(jeu\coups!, 5, 5, 5, 6, "attaque") != nil,
    "3 contre 3 : l'egalite suffit"

-- (13) Sortie le même tour avec reste >= 1, pas avec reste 0.
push helpers.runTest "traversal : sortie le meme tour avec reste >= 1, pas avec reste 0", ->
  jeu = Traversal.vide plat!, 1
  jeu\poser 5, 5, "explorateur", 1
  helpers.assertTrue trouver(jeu\coups!, 5, 5, 5, 0, "sortie") != nil,
    "cout 4, reste 1 : sortie proposee"
  jeu2 = Traversal.vide plat!, 1
  jeu2\poser 5, 6, "explorateur", 1
  sorties = [c for c in *jeu2\coups! when c.x1 == 5 and c.y1 == 6 and c.genre == "sortie"]
  helpers.assertEqual #sorties, 0, "cout 5, reste 0 : aucune sortie"
  jeu3 = Traversal.vide plat!, 1
  jeu3\poser 3, 1, "explorateur", 1
  helpers.assertTrue trouver(jeu3\coups!, 3, 1, 3, 0, "sortie") != nil,
    "piece deja sur la rangee de sortie : sortie proposee"

-- (14) Sorties multiples par plusieurs colonnes.
push helpers.runTest "traversal : sorties multiples par plusieurs colonnes", ->
  jeu = Traversal.vide plat!, 1
  jeu\poser 5, 2, "explorateur", 1
  cols = colonnes_sortie jeu\coups!, 5, 2
  table.sort cols
  helpers.assertEqual concat(cols, ","), "2,3,4,5,6,7,8",
    "7 colonnes de sortie (cout |5-x|+1 <= 4)"

-- (15) Saut bloqué par une pièce intermédiaire.
push helpers.runTest "traversal : saut bloque par une piece intermediaire", ->
  H = plat!
  H[5][7] = 16
  jeu = Traversal.vide H, 1
  jeu\poser 5, 5, "explorateur", 1
  jeu\poser 6, 5, "avant_garde", 1
  helpers.assertEqual #coups_vers(jeu\coups!, 5, 5, 7, 5), 0,
    "intermediaire ami : aucun coup vers 7,5"
  jeu2 = Traversal.vide H, 1
  jeu2\poser 5, 5, "explorateur", 1
  jeu2\poser 6, 5, "sentinelle", 2
  helpers.assertEqual #coups_vers(jeu2\coups!, 5, 5, 7, 5), 0,
    "intermediaire ennemi : aucun coup vers 7,5"
  jeu3 = Traversal.vide H, 1
  jeu3\poser 5, 5, "explorateur", 1
  c = trouver jeu3\coups!, 5, 5, 7, 5, "pas"
  helpers.assertTrue c != nil, "temoin : sans bloqueur le saut existe"
  helpers.assertEqual c.special, "saut", "c'est bien un saut"

-- (16) Diagonale et saut ignorent la hauteur.
push helpers.runTest "traversal : diagonale et saut ignorent la hauteur", ->
  H = plat!
  H[5][5] = 0
  H[6][6] = 0
  H[5][6] = 16
  H[6][5] = 16
  H[5][7] = 16
  jeu = Traversal.vide H, 1
  jeu\poser 5, 5, "explorateur", 1
  d = trouver jeu\coups!, 5, 5, 6, 6, "pas"
  helpers.assertTrue d != nil, "diagonale proposee malgre les murs de 16"
  helpers.assertEqual d.special, "diagonale", "c'est bien une diagonale"
  s = trouver jeu\coups!, 5, 5, 7, 5, "pas"
  helpers.assertTrue s != nil, "saut propose malgre la hauteur 16 a l'arrivee"
  helpers.assertEqual s.special, "saut", "c'est bien un saut"

-- (17) Diagonale qui attaque.
push helpers.runTest "traversal : diagonale qui attaque", ->
  H = plat!
  H[5][5] = 10
  H[6][6] = 0
  H[5][6] = 16
  H[6][5] = 16
  jeu = Traversal.vide H, 1
  jeu\poser 5, 5, "explorateur", 1
  jeu\poser 6, 6, "explorateur", 2
  c = trouver jeu\coups!, 5, 5, 6, 6, "attaque"
  helpers.assertTrue c != nil, "diagonale vers l'ennemi inatteignable autrement"
  helpers.assertEqual c.special, "diagonale", "c'est bien une diagonale"
  helpers.assertEqual c.force_att, 2, "1 (base) + 1 (plus haut)"
  helpers.assertEqual c.force_def, 1, "defense sans renfort"

-- (18) Diagonale et saut qui sortent.
push helpers.runTest "traversal : diagonale et saut qui sortent", ->
  jeu = Traversal.vide plat!, 1
  jeu\poser 5, 1, "explorateur", 1
  jeu\poser 6, 1, "explorateur", 2
  d = trouver jeu\coups!, 5, 1, 6, 0, "sortie"
  helpers.assertTrue d != nil, "diagonale vers le hors-plateau : sortie speciale"
  helpers.assertEqual d.special, "diagonale", "c'est bien une diagonale"
  helpers.assertTrue trouver(jeu\coups!, 5, 1, 6, 1, "sortie") == nil,
    "pas de sortie normale par la colonne occupee"
  jeu2 = Traversal.vide plat!, 1
  jeu2\poser 5, 2, "explorateur", 1
  horiz = coups_vers jeu2\coups!, 5, 2, 5, 0
  helpers.assertEqual #horiz, 1, "une seule sortie par la colonne du saut (pas de doublon)"
  helpers.assertEqual horiz[1].genre, "sortie", "le saut par-dessus la rangee de sortie sort"

-- (19) jouer/annuler sur 100 coups pseudo-aléatoires : état identique.
push helpers.runTest "traversal : jouer/annuler sur 100 coups pseudo-aleatoires", ->
  construire = ->
    j = Traversal.vide plat!, 1
    j\poser 5, 5, "explorateur", 1
    j\poser 4, 4, "avant_garde", 1
    j\poser 7, 3, "sentinelle", 1
    j\poser 5, 8, "explorateur", 2
    j\poser 3, 6, "avant_garde", 2
    j\poser 6, 2, "sentinelle", 2
    j\poser 5, 2, "explorateur", 1
    j
  jeu = construire!
  for i = 1, 100
    coups = jeu\coups!
    if #coups == 0
      jeu = construire!
      coups = jeu\coups!
    helpers.assertTrue #coups > 0, "toujours au moins un coup"
    c = coups[aleatoire #coups]
    avant = serialiser jeu
    jeu\jouer c
    jeu\annuler!
    helpers.assertEqual serialiser(jeu), avant, "etat restaure par annuler (coup #{i})"
    if i % 5 == 0
      jeu\jouer coups[aleatoire #coups]
  true

-- (20) Score et sorties après une sortie.
push helpers.runTest "traversal : score et sorties apres une sortie", ->
  jeu = Traversal.vide plat!, 1
  jeu\poser 5, 2, "explorateur", 1
  jeu\poser 1, 10, "avant_garde", 1
  jeu\poser 1, 1, "sentinelle", 2
  helpers.assertEqual jeu\score(1), 0, "score nul avant"
  helpers.assertEqual #jeu\sorties!, 0, "aucune sortie avant"
  c = trouver jeu\coups!, 5, 2, 5, 0, "sortie"
  helpers.assertTrue c != nil, "sortie disponible"
  jeu\jouer c
  helpers.assertTrue jeu\piece(5, 2) == nil, "piece retiree du plateau"
  helpers.assertEqual #jeu\sorties!, 1, "une sortie enregistree"
  helpers.assertEqual jeu\sorties![1].camp, 1, "camp de la sortie"
  helpers.assertEqual jeu\sorties![1].type, "explorateur", "type de la sortie"
  helpers.assertEqual jeu\score(1), 1, "score = force de l'explorateur"
  helpers.assertEqual jeu\score(2), 0, "score adverse inchange"
  helpers.assertEqual jeu\joueur!, 2, "trait change"
  jeu\annuler!
  helpers.assertTrue jeu\piece(5, 2) != nil, "piece restauree par annuler"
  helpers.assertEqual jeu\score(1), 0, "score restaure"
  helpers.assertEqual #jeu\sorties!, 0, "sorties restaurees"
  helpers.assertEqual jeu\joueur!, 1, "trait restaure"

-- (21) coups! déterministe : deux appels, même ordre.
push helpers.runTest "traversal : coups! deterministe", ->
  cle = (c) -> "#{c.x1},#{c.y1},#{c.x2},#{c.y2},#{c.genre},#{c.special or '-'}"
  jeu = Traversal.depuis_hauteurs plat!
  a = [cle(c) for c in *jeu\coups!]
  b = [cle(c) for c in *jeu\coups!]
  helpers.assertEqual concat(a, "|"), concat(b, "|"), "deux appels identiques"

-- (22) Sentinelle sortie en premier : victoire immédiate.
push helpers.runTest "traversal : sentinelle sortie en premier = victoire immediate", ->
  jeu = Traversal.vide plat!, 1
  jeu\poser 5, 2, "sentinelle", 1
  jeu\poser 1, 10, "explorateur", 1
  jeu\poser 1, 1, "explorateur", 2
  c = trouver jeu\coups!, 5, 2, 5, 0, "sortie"
  helpers.assertTrue c != nil, "sortie de la sentinelle proposee"
  helpers.assertFalse jeu\fin!, "partie en cours avant la sortie"
  helpers.assertTrue jeu\fini! == nil, "fini! nil avant la sortie"
  helpers.assertTrue jeu\resultat! == nil, "resultat nil avant la sortie"
  jeu\jouer c
  helpers.assertTrue jeu\fin!, "partie finie"
  f = jeu\fini!
  helpers.assertEqual f.vainqueur, 1, "le camp 1 gagne"
  helpers.assertEqual f.raison, "sentinelle", "raison sentinelle"
  helpers.assertEqual jeu\resultat!, "1-0", "resultat 1-0"

-- (23) Sentinelle sortie en second : pas de victoire d'office.
push helpers.runTest "traversal : sentinelle sortie en second = pas de victoire d'office", ->
  jeu = Traversal.vide plat!, 1
  jeu\poser 5, 2, "explorateur", 1
  jeu\poser 1, 10, "avant_garde", 1
  jeu\poser 5, 9, "sentinelle", 2
  jeu\poser 1, 1, "explorateur", 2
  c1 = trouver jeu\coups!, 5, 2, 5, 0, "sortie"
  helpers.assertTrue c1 != nil, "premiere sortie proposee"
  jeu\jouer c1
  helpers.assertFalse jeu\fin!, "pas de fin apres une sortie non sentinelle"
  c2 = trouver jeu\coups!, 5, 9, 5, 11, "sortie"
  helpers.assertTrue c2 != nil, "sortie de la sentinelle proposee en second"
  jeu\jouer c2
  helpers.assertTrue jeu\fin!, "partie finie apres deux sorties"
  f = jeu\fini!
  helpers.assertEqual f.raison, "deux_pieces", "raison deux_pieces, pas sentinelle"
  helpers.assertEqual f.vainqueur, 2, "le camp 2 gagne aux points (3 contre 1)"
  helpers.assertEqual jeu\resultat!, "0-1", "resultat 0-1"

-- (24) Deux sorties : victoire aux points.
push helpers.runTest "traversal : deux sorties = victoire aux points", ->
  jeu = Traversal.vide plat!, 1
  jeu\poser 5, 2, "explorateur", 1
  jeu\poser 1, 10, "sentinelle", 1
  jeu\poser 5, 9, "avant_garde", 2
  jeu\poser 1, 1, "explorateur", 2
  c1 = trouver jeu\coups!, 5, 2, 5, 0, "sortie"
  helpers.assertTrue c1 != nil, "premiere sortie proposee"
  jeu\jouer c1
  helpers.assertFalse jeu\fin!, "pas de fin apres une seule sortie"
  c2 = trouver jeu\coups!, 5, 9, 5, 11, "sortie"
  helpers.assertTrue c2 != nil, "seconde sortie proposee"
  jeu\jouer c2
  helpers.assertTrue jeu\fin!, "partie finie"
  f = jeu\fini!
  helpers.assertEqual f.raison, "deux_pieces", "raison deux_pieces"
  helpers.assertEqual jeu\score(1), 1, "score camp 1"
  helpers.assertEqual jeu\score(2), 2, "score camp 2"
  helpers.assertEqual f.vainqueur, 2, "le camp 2 gagne aux points"
  helpers.assertEqual jeu\resultat!, "0-1", "resultat 0-1"

-- (25) Deux sorties à égalité : nulle.
push helpers.runTest "traversal : deux sorties a egalite = nulle", ->
  jeu = Traversal.vide plat!, 1
  jeu\poser 5, 2, "explorateur", 1
  jeu\poser 1, 10, "sentinelle", 1
  jeu\poser 5, 9, "explorateur", 2
  jeu\poser 1, 1, "sentinelle", 2
  c1 = trouver jeu\coups!, 5, 2, 5, 0, "sortie"
  helpers.assertTrue c1 != nil, "premiere sortie proposee"
  jeu\jouer c1
  c2 = trouver jeu\coups!, 5, 9, 5, 11, "sortie"
  helpers.assertTrue c2 != nil, "seconde sortie proposee"
  jeu\jouer c2
  helpers.assertTrue jeu\fin!, "partie finie"
  f = jeu\fini!
  helpers.assertEqual f.raison, "deux_pieces", "raison deux_pieces"
  helpers.assertEqual jeu\score(1), 1, "score camp 1"
  helpers.assertEqual jeu\score(2), 1, "score camp 2"
  helpers.assertEqual f.vainqueur, "nulle", "egalite = nulle"
  helpers.assertEqual jeu\resultat!, "1/2-1/2", "resultat 1/2-1/2"

-- (26) Élimination avec bonus de la plus forte pièce restante.
push helpers.runTest "traversal : elimination avec bonus de la plus forte piece restante", ->
  jeu = Traversal.vide plat!, 1
  jeu\poser 5, 5, "sentinelle", 1
  jeu\poser 1, 10, "explorateur", 1
  jeu\poser 5, 6, "explorateur", 2
  c = trouver jeu\coups!, 5, 5, 5, 6, "attaque"
  helpers.assertTrue c != nil, "attaque proposee"
  helpers.assertFalse jeu\fin!, "partie en cours avant l'attaque"
  jeu\jouer c
  helpers.assertTrue jeu\fin!, "partie finie par elimination"
  f = jeu\fini!
  helpers.assertEqual f.raison, "elimination", "raison elimination"
  helpers.assertEqual jeu\score(1), 3, "camp 1 : bonus de la sentinelle restante (3)"
  helpers.assertEqual jeu\score(2), 0, "camp 2 : aucun bonus"
  helpers.assertEqual f.vainqueur, 1, "le camp 1 gagne"
  helpers.assertEqual jeu\resultat!, "1-0", "resultat 1-0"

-- (27) coups! vide après la fin (sentinelle, deux pièces, élimination).
push helpers.runTest "traversal : coups! vide apres la fin", ->
  j1 = Traversal.vide plat!, 1
  j1\poser 5, 2, "sentinelle", 1
  j1\poser 1, 1, "explorateur", 2
  s1 = trouver j1\coups!, 5, 2, 5, 0, "sortie"
  helpers.assertTrue s1 != nil, "sortie sentinelle proposee"
  j1\jouer s1
  helpers.assertTrue j1\fin!, "fin sentinelle"
  helpers.assertEqual #j1\coups!, 0, "coups! vide apres sentinelle"
  j2 = Traversal.vide plat!, 1
  j2\poser 5, 2, "explorateur", 1
  j2\poser 1, 10, "sentinelle", 1
  j2\poser 5, 9, "explorateur", 2
  j2\poser 1, 1, "sentinelle", 2
  a1 = trouver j2\coups!, 5, 2, 5, 0, "sortie"
  helpers.assertTrue a1 != nil, "premiere sortie proposee"
  j2\jouer a1
  a2 = trouver j2\coups!, 5, 9, 5, 11, "sortie"
  helpers.assertTrue a2 != nil, "seconde sortie proposee"
  j2\jouer a2
  helpers.assertTrue j2\fin!, "fin deux_pieces"
  helpers.assertEqual #j2\coups!, 0, "coups! vide apres deux_pieces"
  j3 = Traversal.vide plat!, 1
  j3\poser 5, 5, "sentinelle", 1
  j3\poser 1, 10, "explorateur", 1
  j3\poser 5, 6, "explorateur", 2
  e1 = trouver j3\coups!, 5, 5, 5, 6, "attaque"
  helpers.assertTrue e1 != nil, "attaque proposee"
  j3\jouer e1
  helpers.assertTrue j3\fin!, "fin elimination"
  helpers.assertEqual #j3\coups!, 0, "coups! vide apres elimination"

-- (28) annuler! après chaque fin : fin! faux, scores identiques à avant.
push helpers.runTest "traversal : annuler! restaure fin et scores apres chaque fin", ->
  jeu = Traversal.vide plat!, 1
  jeu\poser 5, 2, "sentinelle", 1
  jeu\poser 1, 10, "explorateur", 1
  jeu\poser 1, 1, "explorateur", 2
  c = trouver jeu\coups!, 5, 2, 5, 0, "sortie"
  jeu\jouer c
  helpers.assertTrue jeu\fin!, "fin sentinelle"
  jeu\annuler!
  helpers.assertFalse jeu\fin!, "plus de fin apres annuler (sentinelle)"
  helpers.assertTrue jeu\fini! == nil, "fini! nil (sentinelle)"
  helpers.assertTrue jeu\resultat! == nil, "resultat nil (sentinelle)"
  helpers.assertEqual jeu\score(1), 0, "score camp 1 restaure (sentinelle)"
  helpers.assertEqual jeu\score(2), 0, "score camp 2 restaure (sentinelle)"
  helpers.assertTrue jeu\piece(5, 2) != nil, "piece restauree (sentinelle)"
  helpers.assertEqual jeu\joueur!, 1, "trait restaure (sentinelle)"
  deux = Traversal.vide plat!, 1
  deux\poser 5, 2, "explorateur", 1
  deux\poser 1, 10, "sentinelle", 1
  deux\poser 5, 9, "avant_garde", 2
  deux\poser 1, 1, "explorateur", 2
  d1 = trouver deux\coups!, 5, 2, 5, 0, "sortie"
  deux\jouer d1
  s1avant, s2avant = deux\score(1), deux\score(2)
  d2 = trouver deux\coups!, 5, 9, 5, 11, "sortie"
  deux\jouer d2
  helpers.assertTrue deux\fin!, "fin deux_pieces"
  deux\annuler!
  helpers.assertFalse deux\fin!, "plus de fin apres annuler (deux_pieces)"
  helpers.assertTrue deux\fini! == nil, "fini! nil (deux_pieces)"
  helpers.assertTrue deux\resultat! == nil, "resultat nil (deux_pieces)"
  helpers.assertEqual deux\score(1), s1avant, "score camp 1 restaure (deux_pieces)"
  helpers.assertEqual deux\score(2), s2avant, "score camp 2 restaure (deux_pieces)"
  helpers.assertTrue deux\piece(5, 9) != nil, "piece restauree (deux_pieces)"
  helpers.assertEqual deux\joueur!, 2, "trait restaure (deux_pieces)"
  elim = Traversal.vide plat!, 1
  elim\poser 5, 5, "sentinelle", 1
  elim\poser 1, 10, "explorateur", 1
  elim\poser 5, 6, "explorateur", 2
  e = trouver elim\coups!, 5, 5, 5, 6, "attaque"
  elim\jouer e
  helpers.assertTrue elim\fin!, "fin elimination"
  helpers.assertEqual elim\score(1), 3, "bonus applique avant annuler"
  elim\annuler!
  helpers.assertFalse elim\fin!, "plus de fin apres annuler (elimination)"
  helpers.assertTrue elim\fini! == nil, "fini! nil (elimination)"
  helpers.assertTrue elim\resultat! == nil, "resultat nil (elimination)"
  helpers.assertEqual elim\score(1), 0, "score camp 1 restaure, bonus retire"
  helpers.assertEqual elim\score(2), 0, "score camp 2 restaure"
  helpers.assertTrue elim\piece(5, 5) != nil, "attaquant restaure"
  helpers.assertTrue elim\piece(5, 6) != nil, "prise restauree"
  helpers.assertEqual elim\joueur!, 1, "trait restaure (elimination)"

os.exit 1 if not helpers.report results
print "All tests passed"
