-- test_bg_traversal.moon
-- Tests des sous-lots 1a–1c : le cœur des règles, la fin de partie complète
-- (sous-lots 1a–1b), puis le journal, l'export / import, le hachage et
-- l'évaluation (sous-lot 1c) dans `bg_traversal.moon`
-- (spec docs/superpowers/specs/2026-10-20-traversal-design.md §1–§3, §8.1–§8.2).
helpers = require "test.helpers"
Traversal = require "bg_traversal"
Recherche = require "bg_search"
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

-- Découpe un texte en lignes, lignes vides conservées.
decouper = (texte) ->
  lignes = {}
  for l in (texte .. "\n")\gmatch "(.-)\n"
    lignes[#lignes + 1] = l
  lignes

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

-- (29) Limite de 200 coups : score différent → victoire aux points.
push helpers.runTest "traversal : limite 200 = victoire aux points", ->
  jeu = Traversal.vide plat!, 1
  jeu\poser 5, 2, "explorateur", 1
  jeu\poser 1, 10, "sentinelle", 1
  jeu\poser 8, 8, "explorateur", 2
  jeu\poser 1, 1, "sentinelle", 2
  c1 = trouver jeu\coups!, 5, 2, 5, 0, "sortie"
  helpers.assertTrue c1 != nil, "sortie proposee"
  jeu\jouer c1
  helpers.assertFalse jeu\fin!, "pas de fin apres une seule sortie"
  helpers.assertEqual jeu\score(1), 1, "score camp 1"
  jeu.nb_coups = 199
  c2 = trouver jeu\coups!, 1, 1, 1, 2, "pas"
  helpers.assertTrue c2 != nil, "pas propose pour le camp 2"
  jeu\jouer c2
  helpers.assertEqual jeu.nb_coups, 200, "200e pli"
  helpers.assertTrue jeu\fin!, "partie finie a 200 plis"
  f = jeu\fini!
  helpers.assertEqual f.vainqueur, 1, "le camp 1 gagne aux points"
  helpers.assertEqual f.raison, "limite", "raison limite"
  helpers.assertEqual f.detail, "points", "detail points"
  helpers.assertEqual jeu\resultat!, "1-0", "resultat 1-0"

-- (30) Limite de 200 coups à score égal : pièce la plus proche gagne.
push helpers.runTest "traversal : limite 200 = victoire a l'avancee", ->
  jeu = Traversal.vide plat!, 1
  jeu\poser 5, 2, "explorateur", 1
  jeu\poser 1, 10, "sentinelle", 1
  jeu\poser 5, 8, "explorateur", 2
  jeu\poser 1, 1, "sentinelle", 2
  jeu.nb_coups = 199
  c = trouver jeu\coups!, 1, 10, 1, 9, "pas"
  helpers.assertTrue c != nil, "pas propose pour le camp 1"
  jeu\jouer c
  helpers.assertTrue jeu\fin!, "partie finie a 200 plis"
  f = jeu\fini!
  helpers.assertEqual f.vainqueur, 1, "le camp 1 gagne a l'avancee (distance 1 contre 2)"
  helpers.assertEqual f.raison, "limite", "raison limite"
  helpers.assertEqual f.detail, "avancee", "detail avancee"
  helpers.assertEqual jeu\resultat!, "1-0", "resultat 1-0"

-- (31) Limite à égalité de distance : la pièce la plus forte gagne.
push helpers.runTest "traversal : limite 200 = avancee departagee par la force", ->
  jeu = Traversal.vide plat!, 1
  jeu\poser 5, 3, "sentinelle", 1
  jeu\poser 1, 10, "explorateur", 1
  jeu\poser 5, 8, "explorateur", 2
  jeu\poser 1, 1, "explorateur", 2
  jeu.nb_coups = 199
  c = trouver jeu\coups!, 1, 10, 2, 10, "pas"
  helpers.assertTrue c != nil, "pas propose pour le camp 1"
  jeu\jouer c
  helpers.assertTrue jeu\fin!, "partie finie a 200 plis"
  f = jeu\fini!
  helpers.assertEqual f.vainqueur, 1, "le camp 1 gagne (sentinelle contre explorateur a distance 2)"
  helpers.assertEqual f.raison, "limite", "raison limite"
  helpers.assertEqual f.detail, "avancee", "detail avancee"

-- (32) Limite à égalité complète : nulle.
push helpers.runTest "traversal : limite 200 = nulle si egalite complete", ->
  jeu = Traversal.vide plat!, 1
  jeu\poser 5, 2, "explorateur", 1
  jeu\poser 1, 10, "sentinelle", 1
  jeu\poser 5, 9, "explorateur", 2
  jeu\poser 1, 1, "sentinelle", 2
  jeu.nb_coups = 199
  c = trouver jeu\coups!, 1, 10, 1, 9, "pas"
  helpers.assertTrue c != nil, "pas propose pour le camp 1"
  jeu\jouer c
  helpers.assertTrue jeu\fin!, "partie finie a 200 plis"
  f = jeu\fini!
  helpers.assertEqual f.vainqueur, "nulle", "egalite distance 1 et force 1 = nulle"
  helpers.assertEqual f.raison, "limite", "raison limite"
  helpers.assertTrue f.detail == nil, "detail nil"
  helpers.assertEqual jeu\resultat!, "1/2-1/2", "resultat 1/2-1/2"

-- (33) Pas de fin à 199 coups : le seuil est exactement 200.
push helpers.runTest "traversal : pas de fin a 199 coups", ->
  jeu = Traversal.vide plat!, 1
  jeu\poser 2, 5, "explorateur", 1
  jeu\poser 1, 10, "sentinelle", 1
  jeu\poser 9, 5, "explorateur", 2
  jeu\poser 10, 1, "sentinelle", 2
  jeu.nb_coups = 198
  c1 = trouver jeu\coups!, 2, 5, 2, 4, "pas"
  helpers.assertTrue c1 != nil, "pas propose (coup 199)"
  jeu\jouer c1
  helpers.assertEqual jeu.nb_coups, 199, "199e pli"
  helpers.assertFalse jeu\fin!, "pas de fin a 199 coups"
  c2 = trouver jeu\coups!, 9, 5, 9, 6, "pas"
  helpers.assertTrue c2 != nil, "pas propose (coup 200)"
  jeu\jouer c2
  helpers.assertEqual jeu.nb_coups, 200, "200e pli"
  helpers.assertTrue jeu\fin!, "fin a 200 coups"
  helpers.assertEqual jeu\fini!.raison, "limite", "raison limite"

-- (34) Répétition : aller-retour de deux pièces, nulle au 12e coup, pas avant.
-- Le cycle (positions P1..P4) exclut la position initiale P0 : après le 11e
-- coup, le premier bloc de 4 contient encore P0 et diffère des deux autres.
sequence_repetition = {
  {4, 5, 5, 5}, {7, 7, 7, 6}, {5, 5, 5, 6}, {7, 6, 7, 7},
  {5, 6, 5, 5}, {7, 7, 7, 6}, {5, 5, 5, 6}, {7, 6, 7, 7},
  {5, 6, 5, 5}, {7, 7, 7, 6}, {5, 5, 5, 6}, {7, 6, 7, 7}
}
push helpers.runTest "traversal : repetition = nulle au 12e coup, pas avant", ->
  jeu = Traversal.vide plat!, 1
  jeu\poser 4, 5, "explorateur", 1
  jeu\poser 7, 7, "explorateur", 2
  helpers.assertEqual #jeu.historique, 1, "l'historique contient la position initiale"
  for i, m in ipairs sequence_repetition
    c = trouver jeu\coups!, m[1], m[2], m[3], m[4], "pas"
    helpers.assertTrue c != nil, "pas propose (coup #{i})"
    jeu\jouer c
    if i < 12
      helpers.assertFalse jeu\fin!, "pas de fin avant le 12e coup (coup #{i})"
      helpers.assertEqual #jeu.historique, i + 1, "une cle par coup (coup #{i})"
  helpers.assertTrue jeu\fin!, "partie finie au 12e coup"
  f = jeu\fini!
  helpers.assertEqual f.vainqueur, "nulle", "repetition = nulle"
  helpers.assertEqual f.raison, "repetition", "raison repetition"
  helpers.assertEqual jeu\resultat!, "1/2-1/2", "resultat 1/2-1/2"
  helpers.assertEqual #jeu.historique, 13, "position initiale + 12 cles"

-- (34 bis) Répétition d'un cycle qui REPASSE par la position initiale : comme
-- le moteur de référence (historique des positions d'après-coup seulement),
-- la nulle tombe au 12e coup et non au 11e.
push helpers.runTest "traversal : repetition passant par la position initiale = nulle au 12e coup", ->
  jeu = Traversal.vide plat!, 1
  jeu\poser 4, 5, "explorateur", 1
  jeu\poser 7, 7, "explorateur", 2
  cycle = {{4, 5, 5, 5}, {7, 7, 7, 6}, {5, 5, 4, 5}, {7, 6, 7, 7}}
  for i = 1, 12
    m = cycle[(i - 1) % 4 + 1]
    c = trouver jeu\coups!, m[1], m[2], m[3], m[4], "pas"
    helpers.assertTrue c != nil, "pas propose (coup #{i})"
    jeu\jouer c
    if i < 12
      helpers.assertFalse jeu\fin!, "pas de fin avant le 12e coup (coup #{i})"
  helpers.assertTrue jeu\fin!, "nulle au 12e coup"
  helpers.assertEqual jeu\fini!.raison, "repetition", "raison repetition"

-- (35) Blocage : le camp sans aucun coup perd.
-- La sentinelle du camp 2 en (5,5) (hauteur 0) est cerclée par quatre
-- sentinelles du camp 1 (hauteur 2) : attaquer vers le haut coûte 3 et
-- rapporte 3 − 1 = 2 contre 3, donc aucune attaque n'est légale et aucun
-- passage n'est possible (spec §1, D5 et D15).
blocage_H = ->
  H = plat!
  H[5][4] = 2
  H[5][6] = 2
  H[4][5] = 2
  H[6][5] = 2
  H
push helpers.runTest "traversal : blocage = le camp bloque perd", ->
  jeu = Traversal.vide blocage_H!, 1
  jeu\poser 5, 5, "sentinelle", 2
  jeu\poser 4, 5, "sentinelle", 1
  jeu\poser 6, 5, "sentinelle", 1
  jeu\poser 5, 4, "sentinelle", 1
  jeu\poser 5, 6, "sentinelle", 1
  jeu\poser 1, 1, "explorateur", 1
  c = trouver jeu\coups!, 1, 1, 1, 2, "pas"
  helpers.assertTrue c != nil, "pas propose pour le camp 1"
  helpers.assertFalse jeu\fin!, "partie en cours avant le coup"
  jeu\jouer c
  helpers.assertTrue jeu\fin!, "partie finie par blocage"
  f = jeu\fini!
  helpers.assertEqual f.vainqueur, 1, "le camp 1 gagne, le camp 2 bloque perd"
  helpers.assertEqual f.raison, "blocage", "raison blocage"
  helpers.assertEqual jeu\resultat!, "1-0", "resultat 1-0"

-- (36) annuler! après limite, répétition et blocage : fin effacée, historique restauré.
push helpers.runTest "traversal : annuler! restaure fin et historique apres limite, repetition, blocage", ->
  jeu = Traversal.vide plat!, 1
  jeu\poser 5, 2, "explorateur", 1
  jeu\poser 1, 10, "sentinelle", 1
  jeu\poser 8, 8, "explorateur", 2
  jeu\poser 1, 1, "sentinelle", 2
  s = trouver jeu\coups!, 5, 2, 5, 0, "sortie"
  jeu\jouer s
  jeu.nb_coups = 199
  h_limite = #jeu.historique
  c = trouver jeu\coups!, 1, 1, 1, 2, "pas"
  jeu\jouer c
  helpers.assertTrue jeu\fin!, "fin limite"
  helpers.assertEqual jeu\fini!.raison, "limite", "raison limite"
  jeu\annuler!
  helpers.assertFalse jeu\fin!, "plus de fin apres annuler (limite)"
  helpers.assertTrue jeu\fini! == nil, "fini! nil (limite)"
  helpers.assertTrue jeu\resultat! == nil, "resultat nil (limite)"
  helpers.assertEqual #jeu.historique, h_limite, "historique restaure (limite)"
  helpers.assertEqual jeu.nb_coups, 199, "compteur restaure (limite)"
  helpers.assertEqual jeu\joueur!, 2, "trait restaure (limite)"
  helpers.assertEqual jeu\score(1), 1, "score camp 1 conserve (limite)"
  rep = Traversal.vide plat!, 1
  rep\poser 4, 5, "explorateur", 1
  rep\poser 7, 7, "explorateur", 2
  for i, m in ipairs sequence_repetition
    rc = trouver rep\coups!, m[1], m[2], m[3], m[4], "pas"
    helpers.assertTrue rc != nil, "pas propose en repetition (coup #{i})"
    if i < 12
      rep\jouer rc
    else
      h_rep = #rep.historique
      helpers.assertEqual h_rep, 12, "12 cles avant le 12e coup"
      rep\jouer rc
      helpers.assertTrue rep\fin!, "fin repetition"
      helpers.assertEqual rep\fini!.raison, "repetition", "raison repetition"
      rep\annuler!
      helpers.assertFalse rep\fin!, "plus de fin apres annuler (repetition)"
      helpers.assertTrue rep\fini! == nil, "fini! nil (repetition)"
      helpers.assertEqual #rep.historique, h_rep, "historique restaure (repetition)"
      helpers.assertEqual rep\joueur!, 2, "trait restaure (repetition)"
  bl = Traversal.vide blocage_H!, 1
  bl\poser 5, 5, "sentinelle", 2
  bl\poser 4, 5, "sentinelle", 1
  bl\poser 6, 5, "sentinelle", 1
  bl\poser 5, 4, "sentinelle", 1
  bl\poser 5, 6, "sentinelle", 1
  bl\poser 1, 1, "explorateur", 1
  h_bl = #bl.historique
  bc = trouver bl\coups!, 1, 1, 1, 2, "pas"
  bl\jouer bc
  helpers.assertTrue bl\fin!, "fin blocage"
  helpers.assertEqual bl\fini!.raison, "blocage", "raison blocage"
  bl\annuler!
  helpers.assertFalse bl\fin!, "plus de fin apres annuler (blocage)"
  helpers.assertTrue bl\fini! == nil, "fini! nil (blocage)"
  helpers.assertEqual #bl.historique, h_bl, "historique restaure (blocage)"
  helpers.assertEqual bl\joueur!, 1, "trait restaure (blocage)"

-- ===========================================================================
-- Sous-lot 1c : journal (spec §8.1), export / import (spec §8.2), hachage,
-- évaluation et constructeur `commencer`.
-- ===========================================================================

-- (37) Jetons du journal : pas, attaque, sortie des deux camps.
push helpers.runTest "traversal : jetons du journal (pas, attaque, sorties)", ->
  pas = Traversal.vide plat!, 1
  pas\poser 5, 10, "explorateur", 1
  c = trouver pas\coups!, 5, 10, 5, 9, "pas"
  helpers.assertTrue c != nil, "pas propose"
  helpers.assertEqual pas\jeton(c), "e1e2", "jeton d'un pas (y moteur 10 = rangee 1)"
  att = Traversal.vide plat!, 1
  att\poser 5, 10, "sentinelle", 1
  att\poser 5, 9, "explorateur", 2
  a = trouver att\coups!, 5, 10, 5, 9, "attaque"
  helpers.assertTrue a != nil, "attaque proposee"
  helpers.assertEqual att\jeton(a), "e1xe2", "jeton d'une attaque (le x est decoratif)"
  s1 = Traversal.vide plat!, 1
  s1\poser 5, 1, "explorateur", 1
  o1 = trouver s1\coups!, 5, 1, 5, 0, "sortie"
  helpers.assertTrue o1 != nil, "sortie du camp 1 proposee"
  helpers.assertEqual s1\jeton(o1), "e10e11", "sortie du camp 1 : rangee virtuelle 11"
  s2 = Traversal.vide plat!, 2
  s2\poser 5, 10, "explorateur", 2
  o2 = trouver s2\coups!, 5, 10, 5, 11, "sortie"
  helpers.assertTrue o2 != nil, "sortie du camp 2 proposee"
  helpers.assertEqual s2\jeton(o2), "e1e0", "sortie du camp 2 : rangee virtuelle 0"

-- (38) coup_depuis_jeton : aller-retour sur TOUS les coups de la position de
-- départ, jetons deux à deux distincts.
push helpers.runTest "traversal : coup_depuis_jeton aller-retour sur la position de depart", ->
  jeu = Traversal.depuis_hauteurs plat!
  coups = jeu\coups!
  helpers.assertTrue #coups > 0, "des coups au depart"
  vus = {}
  for c in *coups
    jeton = jeu\jeton c
    helpers.assertFalse vus[jeton], "jeton unique : #{jeton}"
    vus[jeton] = true
    r = jeu\coup_depuis_jeton jeton
    helpers.assertTrue r != nil, "jeton relu : #{jeton}"
    helpers.assertEqual "#{r.x1},#{r.y1},#{r.x2},#{r.y2},#{r.genre}",
      "#{c.x1},#{c.y1},#{c.x2},#{c.y2},#{c.genre}", "meme coup pour #{jeton}"
  helpers.assertTrue jeu\coup_depuis_jeton("zz9") == nil, "jeton inconnu : nil"
  helpers.assertTrue jeu\coup_depuis_jeton("") == nil, "jeton vide : nil"

-- (39) exporter! puis importer : même exporter!, même hachage, même journal.
push helpers.runTest "traversal : exporter!/importer aller-retour", ->
  neuf = Traversal.commencer {mode: "plaines", graine: 20261020}
  texte_vide = neuf\exporter!
  vide, e0 = Traversal.importer texte_vide
  helpers.assertTrue vide != nil, "import d'une partie sans coup : #{e0}"
  helpers.assertEqual vide\exporter!, texte_vide, "export identique, journal vide"
  jeu = Traversal.commencer {mode: "montagnes", graine: 20261020}
  helpers.assertEqual jeu.mode, "montagnes", "mode memorise"
  helpers.assertEqual jeu.graine, 20261020, "graine memorisee"
  rejoues = 0
  for i = 1, 6
    coups = jeu\coups!
    break if #coups == 0
    jeu\jouer coups[aleatoire #coups]
    rejoues += 1
  helpers.assertTrue rejoues > 0, "des coups ont ete joues"
  helpers.assertEqual #jeu\coups_joues!, rejoues, "un jeton par coup joue"
  texte = jeu\exporter!
  importe, err = Traversal.importer texte
  helpers.assertTrue importe != nil, "import reussi : #{err}"
  helpers.assertEqual importe\exporter!, texte, "meme export apres import"
  h1a, h2a = jeu\hachage!
  h1b, h2b = importe\hachage!
  helpers.assertEqual h1b, h1a, "h1 identique apres import"
  helpers.assertEqual h2b, h2a, "h2 identique apres import"
  helpers.assertEqual #importe\coups_joues!, rejoues, "meme journal"
  helpers.assertEqual concat(importe\coups_joues!, "|"), concat(jeu\coups_joues!, "|"), "memes jetons"
  helpers.assertEqual importe\joueur!, jeu\joueur!, "meme camp au trait"
  helpers.assertEqual importe\score(1), jeu\score(1), "meme score camp 1"
  helpers.assertEqual importe\score(2), jeu\score(2), "meme score camp 2"
  helpers.assertEqual importe.mode, jeu.mode, "meme mode"
  helpers.assertEqual importe.graine, jeu.graine, "meme graine"
  -- annuler! depile le journal d'un import comme celui d'une partie neuve
  importe\annuler!
  helpers.assertEqual #importe\coups_joues!, rejoues - 1, "journal depile par annuler!"
  texte_court = importe\exporter!
  relu, err2 = Traversal.importer texte_court
  helpers.assertTrue relu != nil, "reimport apres annuler! : #{err2}"
  helpers.assertEqual relu\exporter!, texte_court, "toujours reimportable"

-- (40) importer refuse un jeton illégal et un texte mal formé.
push helpers.runTest "traversal : importer refuse un jeton illegal et un texte mal forme", ->
  base = Traversal.commencer {mode: "plaines", graine: 20261020}
  texte = base\exporter!
  mauvais, err = Traversal.importer "n'importe quoi"
  helpers.assertTrue mauvais == nil, "texte mal forme refuse"
  helpers.assertTrue err != nil, "message d'erreur pour le texte mal forme"
  rien, err_vide = Traversal.importer ""
  helpers.assertTrue rien == nil, "texte vide refuse"
  entete = decouper texte
  entete[1] = "un montagnes"
  r1, e1 = Traversal.importer concat entete, "\n"
  helpers.assertTrue r1 == nil, "en-tete invalide refuse"
  helpers.assertTrue e1 != nil, "message d'erreur pour l'en-tete"
  court = decouper texte
  court[12] = nil
  r2, e2 = Traversal.importer concat court, "\n"
  helpers.assertTrue r2 == nil, "nombre de lignes invalide refuse"
  helpers.assertTrue e2 != nil, "message d'erreur pour le nombre de lignes"
  relief = decouper texte
  relief[5] = "abc"
  r3, e3 = Traversal.importer concat relief, "\n"
  helpers.assertTrue r3 == nil, "hauteurs invalides refusees"
  helpers.assertTrue e3 != nil, "message d'erreur pour les hauteurs"
  illegal = decouper texte
  illegal[2] = "a1a2"
  r4, e4 = Traversal.importer concat illegal, "\n"
  helpers.assertTrue r4 == nil, "jeton illegal refuse"
  helpers.assertTrue (e4 or "")\find("jeton") != nil, "message d'erreur du jeton illegal : #{e4}"
  r5, e5 = Traversal.rejouer plat!, 1, {"a1a2"}
  helpers.assertTrue r5 == nil, "rejouer refuse un jeton illegal"
  helpers.assertTrue e5 != nil, "message d'erreur de rejouer"
  r6 = Traversal.rejouer plat!, 1, {}
  helpers.assertTrue r6 != nil, "rejouer sans jeton : position de depart"
  helpers.assertEqual r6\exporter!, (Traversal.depuis_hauteurs plat!)\exporter!, "position de depart reconstruite"

-- (41) commencer est déterministe pour une graine.
push helpers.runTest "traversal : commencer deterministe pour une graine", ->
  a = Traversal.commencer {mode: "aleatoire", graine: 12345}
  b = Traversal.commencer {mode: "aleatoire", graine: 12345}
  c = Traversal.commencer {mode: "aleatoire", graine: 54321}
  helpers.assertTrue a.mode != "aleatoire", "le mode aleatoire est resolu"
  helpers.assertEqual b.mode, a.mode, "meme mode resolu pour la meme graine"
  helpers.assertEqual a.graine, 12345, "graine memorisee"
  helpers.assertEqual b\exporter!, a\exporter!, "meme partie pour la meme graine"
  h1a, h2a = a\hachage!
  h1b, h2b = b\hachage!
  helpers.assertEqual h1b, h1a, "meme h1 pour la meme graine"
  helpers.assertEqual h2b, h2a, "meme h2 pour la meme graine"
  helpers.assertTrue c\exporter! != a\exporter!, "graine differente : carte differente"
  plat1 = Traversal.commencer {mode: "plat", graine: 1}
  plat2 = Traversal.commencer {mode: "plat", graine: 2}
  helpers.assertEqual plat1.mode, "plat", "mode concret conserve"
  helpers.assertEqual serialiser(plat2), serialiser(plat1), "le mode plat ignore la graine"

-- (42) Hachage : même valeur par deux chemins (transposition).
-- Deux pièces par camp, deux ordres de coups indépendants : la position
-- finale est la même, les journaux diffèrent.
push helpers.runTest "traversal : hachage egal par deux chemins (transposition)", ->
  construire = ->
    j = Traversal.vide plat!, 1
    j\poser 4, 5, "explorateur", 1
    j\poser 3, 5, "explorateur", 1
    j\poser 7, 7, "explorateur", 2
    j\poser 8, 7, "explorateur", 2
    j
  jouer_par = (j, x1, y1, x2, y2) ->
    c = trouver j\coups!, x1, y1, x2, y2, "pas"
    helpers.assertTrue c != nil, "pas #{x1},#{y1} -> #{x2},#{y2} propose"
    j\jouer c
  a = construire!
  jouer_par a, 4, 5, 4, 4
  jouer_par a, 7, 7, 7, 6
  jouer_par a, 3, 5, 3, 4
  jouer_par a, 8, 7, 8, 6
  b = construire!
  jouer_par b, 3, 5, 3, 4
  jouer_par b, 8, 7, 8, 6
  jouer_par b, 4, 5, 4, 4
  jouer_par b, 7, 7, 7, 6
  helpers.assertEqual serialiser(b), serialiser(a), "memes pieces par les deux chemins"
  h1a, h2a = a\hachage!
  h1b, h2b = b\hachage!
  helpers.assertEqual h1b, h1a, "meme h1 par transposition"
  helpers.assertEqual h2b, h2a, "meme h2 par transposition"
  helpers.assertEqual #a\coups_joues!, #b\coups_joues!, "meme nombre de coups"
  helpers.assertTrue concat(a\coups_joues!, "|") != concat(b\coups_joues!, "|"),
    "les journaux different, les positions non"
  -- un coup de plus : le hachage change bien
  a3 = a\coups![1]
  a\jouer a3
  h1c, h2c = a\hachage!
  helpers.assertTrue h1c != h1a or h2c != h2a, "le hachage change apres un coup"

-- (43) Hachage restauré par annuler! sur 100 coups pseudo-aléatoires.
push helpers.runTest "traversal : hachage restaure par annuler! sur 100 coups", ->
  jeu = Traversal.depuis_hauteurs plat!
  for i = 1, 100
    coups = jeu\coups!
    if #coups == 0
      jeu = Traversal.depuis_hauteurs plat!
      coups = jeu\coups!
    helpers.assertTrue #coups > 0, "toujours au moins un coup"
    c = coups[aleatoire #coups]
    h1, h2 = jeu\hachage!
    jeu\jouer c
    h1p, h2p = jeu\hachage!
    helpers.assertTrue h1p != h1 or h2p != h2, "le hachage change apres le coup #{i}"
    jeu\annuler!
    r1, r2 = jeu\hachage!
    helpers.assertEqual r1, h1, "h1 restaure par annuler (coup #{i})"
    helpers.assertEqual r2, h2, "h2 restaure par annuler (coup #{i})"
    if i % 5 == 0
      jeu\jouer coups[aleatoire #coups]
  true

-- (44) Évaluation : nulle sur position symétrique, antisymétrique, ±MAT.
push helpers.runTest "traversal : evaluer! antisymetrique et nul sur position symetrique", ->
  sym = Traversal.depuis_hauteurs plat!
  helpers.assertEqual sym\evaluer!, 0, "position de depart symetrique : evaluation nulle"
  a = Traversal.vide plat!, 1
  a\poser 5, 5, "explorateur", 1
  a\poser 8, 8, "avant_garde", 2
  b = Traversal.vide plat!, 2
  b\poser 6, 6, "explorateur", 2
  b\poser 3, 3, "avant_garde", 1
  helpers.assertEqual b\evaluer!, a\evaluer!, "position miroir : meme valeur"
  c = Traversal.vide plat!, 1
  c\poser 6, 6, "explorateur", 2
  c\poser 3, 3, "avant_garde", 1
  helpers.assertEqual a\evaluer! + c\evaluer!, 0, "antisymetrie exacte"
  -- progression : la meme piece plus avancee vaut plus cher
  proche = Traversal.vide plat!, 1
  proche\poser 5, 2, "explorateur", 1
  loin = Traversal.vide plat!, 1
  loin\poser 5, 10, "explorateur", 1
  helpers.assertTrue proche\evaluer! > loin\evaluer!, "une piece avancee vaut plus"
  -- matiere : plus de materiel adverse = evaluation plus basse
  seul = Traversal.vide plat!, 1
  seul\poser 5, 10, "explorateur", 1
  garni = Traversal.vide plat!, 1
  garni\poser 5, 10, "explorateur", 1
  garni\poser 5, 1, "sentinelle", 2
  helpers.assertTrue seul\evaluer! > garni\evaluer!, "le materiel adverse compte"
  -- fin de partie : ±MAT du point de vue du camp au trait
  gagne = Traversal.vide plat!, 1
  gagne\poser 5, 2, "sentinelle", 1
  gagne\poser 1, 1, "explorateur", 2
  sortie = trouver gagne\coups!, 5, 2, 5, 0, "sortie"
  helpers.assertTrue sortie != nil, "sortie de la sentinelle proposee"
  avant_sortie = gagne\evaluer!
  gagne\jouer sortie
  helpers.assertTrue gagne\fin!, "partie finie"
  helpers.assertEqual gagne\joueur!, 2, "le camp 2 est au trait"
  helpers.assertEqual gagne\evaluer!, -Recherche.MAT, "MAT negatif pour le camp au trait perdant"
  gagne\annuler!
  helpers.assertEqual gagne\evaluer!, avant_sortie, "evaluation restauree par annuler!"
  helpers.assertTrue avant_sortie > 0, "le camp 1 est mieux avant la sortie (materiel)"
  nulle = Traversal.vide plat!, 1
  nulle\poser 5, 2, "explorateur", 1
  nulle\poser 1, 10, "sentinelle", 1
  nulle\poser 5, 9, "explorateur", 2
  nulle\poser 1, 1, "sentinelle", 2
  n1 = trouver nulle\coups!, 5, 2, 5, 0, "sortie"
  nulle\jouer n1
  n2 = trouver nulle\coups!, 5, 9, 5, 11, "sortie"
  nulle\jouer n2
  helpers.assertTrue nulle\fin!, "partie finie (deux pieces)"
  helpers.assertEqual nulle\fini!.vainqueur, "nulle", "nulle"
  helpers.assertEqual nulle\evaluer!, 0, "evaluation nulle pour une partie nulle"

-- (45) Contrat bg_search : meilleur_coup profondeur 2 renvoie un coup légal et
-- laisse la position intacte.
push helpers.runTest "traversal : Recherche.meilleur_coup profondeur 2", ->
  jeu = Traversal.commencer {mode: "plaines", graine: 20261020}
  avant = jeu\exporter!
  coups = jeu\coups!
  helpers.assertTrue #coups > 0, "des coups disponibles"
  coup = Recherche.meilleur_coup jeu, {profondeur: 2}
  helpers.assertTrue coup != nil, "un coup est trouve"
  helpers.assertTrue trouver(coups, coup.x1, coup.y1, coup.x2, coup.y2, coup.genre) != nil,
    "le coup rendu est un coup legal de la position"
  helpers.assertEqual jeu\exporter!, avant, "position inchangee apres la recherche"
  h1a, h2a = jeu\hachage!
  h1b, h2b = jeu\hachage!
  helpers.assertEqual h1b, h1a, "h1 stable"
  helpers.assertEqual h2b, h2a, "h2 stable"
  helpers.assertEqual #jeu\coups_joues!, 0, "aucun jeton ajoute par la recherche"

-- Hachage : une pièce sortie de type différent (score différent) donne un
-- hachage différent, partie toujours en cours.
push helpers.runTest "traversal : le hachage distingue le type de la piece sortie", ->
  hs = [[0 for x = 1, 10] for y = 1, 10]
  a = Traversal.vide hs, 1
  a\poser 5, 1, "explorateur", 1
  a\poser 9, 9, "sentinelle", 1
  a\poser 1, 1, "sentinelle", 2
  b = Traversal.vide hs, 1
  b\poser 5, 1, "avant_garde", 1
  b\poser 9, 9, "sentinelle", 1
  b\poser 1, 1, "sentinelle", 2
  for jeu in *{a, b}
    for c in *jeu\coups!
      if c.genre == "sortie" and c.x1 == 5
        jeu\jouer c
        break
  helpers.assertFalse a\fin!, "partie en cours (a)"
  helpers.assertFalse b\fin!, "partie en cours (b)"
  a1, a2 = a\hachage!
  b1, b2 = b\hachage!
  helpers.assertTrue (a1 != b1 or a2 != b2), "hachages differents"

-- Optimisations : le hachage INCRÉMENTAL égale le recalcul complet, et le
-- Dijkstra à seaux rend les mêmes coûts que l'ancien Bellman-Ford, sur des
-- parties aléatoires (coups joués et annulés).
alea = (graine) ->
  etat = graine
  (n) ->
    etat = (etat * 1103515245 + 12345) % 2147483648
    etat % n + 1

push helpers.runTest "traversal : hachage incremental == recalcul complet (300 coups)", ->
  for g = 1, 3
    jeu = Traversal.commencer {mode: "montagnes", graine: g}
    r = alea g
    for i = 1, 300
      break if jeu\fin!
      cs = jeu\coups!
      if r(4) == 1 and #jeu.pile > 0
        jeu\annuler!
      else
        jeu\jouer cs[r #cs]
      a1, a2 = jeu\hachage!
      b1, b2 = Traversal.hachage_reference jeu
      helpers.assertTrue a1 == b1 and a2 == b2, "hachage coherent (graine #{g}, coup #{i})"

push helpers.runTest "traversal : parcours a seaux == parcours de reference (200 positions)", ->
  n = 0
  for g = 1, 4
    jeu = Traversal.commencer {mode: "vallees", graine: 10 + g}
    r = alea 100 + g
    for i = 1, 50
      break if jeu\fin!
      for y = 1, 10
        for x = 1, 10
          p = jeu\piece x, y
          if p
            mv = ({explorateur: 5, avant_garde: 4, sentinelle: 3})[p.type]
            d1, e1 = jeu\parcours x, y, mv, p.camp
            d2, e2 = Traversal.parcours_reference jeu, x, y, mv, p.camp
            for yy = 1, 10
              for xx = 1, 10
                ok = (d1[yy][xx] == d2[yy][xx] or (d1[yy][xx] > mv and d2[yy][xx] > mv)) and (e1[yy][xx] == e2[yy][xx] or (e1[yy][xx] > mv and e2[yy][xx] > mv))
                helpers.assertTrue ok, "couts identiques en #{xx},#{yy} depuis #{x},#{y}"
      n += 1
      cs = jeu\coups!
      jeu\jouer cs[r #cs]
  helpers.assertTrue n >= 100, "assez de positions comparees (#{n})"

-- Chemin rapide de `a_un_coup!` : sur des parties aléatoires à graine fixe,
-- le résultat doit rester EXACTEMENT celui du calcul complet de la liste.
-- On compare à `calculer_coups!` (et non au cache `coups!`) pour que le test
-- porte sur le calcul, pas sur la table déjà mise en cache.
push helpers.runTest "traversal : a_un_coup! == liste recalculee (parties aleatoires)", ->
  modes = {"plat", "plaines", "vallees", "montagnes"}
  positions = 0
  for g = 1, 8
    jeu = Traversal.commencer {mode: modes[(g - 1) % 4 + 1], graine: 700 + g}
    r = alea 800 + g
    for i = 1, 80
      break if jeu\fin!
      attendu = #jeu\calculer_coups! > 0
      helpers.assertEqual jeu\a_un_coup!, attendu,
        "a_un_coup! coherent (graine #{g}, pli #{i})"
      positions += 1
      cs = jeu\coups!
      helpers.assertTrue #cs > 0, "la liste recalculee est non vide (graine #{g}, pli #{i})"
      jeu\jouer cs[r #cs]
  helpers.assertTrue positions >= 300, "assez de positions comparees (#{positions})"

-- Positions SANS aucun pas trivial (toutes les pièces du trait entourées ou
-- bloquées par le relief) où un coup existe malgré tout : attaque, coup
-- spécial de l'explorateur, et spécial rendu nécessaire par le relief.
push helpers.runTest "traversal : a_un_coup! vrai sans pas trivial (attaque, special, relief)", ->
  -- (a) Une seule pièce du camp 1, sentinelle en (5,5) cerclée de quatre
  -- ennemis : aucune case voisine vide, mais (5,4) est attaquable
  -- (force 3 ≥ défense 1, les autres ennemis étant en diagonale de la cible).
  attaque = Traversal.vide plat!, 1
  attaque\poser 5, 5, "sentinelle", 1
  attaque\poser 5, 4, "explorateur", 2
  attaque\poser 5, 6, "avant_garde", 2
  attaque\poser 4, 5, "sentinelle", 2
  attaque\poser 6, 5, "avant_garde", 2
  helpers.assertTrue #attaque\calculer_coups! > 0, "une attaque existe"
  helpers.assertTrue attaque\a_un_coup!, "l'attaque est trouvee sans pas trivial"

  -- (b) Explorateur en (5,5) cerclé d'ennemis : toutes les cases
  -- orthogonales sont occupées, le parcours ne sort pas de la case de
  -- départ, mais une diagonale (6,6) reste vide → coup spécial.
  special = Traversal.vide plat!, 1
  special\poser 5, 5, "explorateur", 1
  special\poser 5, 4, "sentinelle", 2
  special\poser 5, 6, "sentinelle", 2
  special\poser 4, 5, "sentinelle", 2
  special\poser 6, 5, "sentinelle", 2
  helpers.assertTrue #special\calculer_coups! > 0, "un coup special existe"
  helpers.assertTrue special\a_un_coup!, "le special est trouve sans pas trivial"

  -- (c) Relief infranchissable : les quatre voisins sont à 16 (coût 17 > 5)
  -- et vides, donc aucun pas trivial, mais la diagonale ignore la hauteur.
  H = plat!
  H[4][5] = 16
  H[6][5] = 16
  H[5][4] = 16
  H[5][6] = 16
  relief = Traversal.vide H, 1
  relief\poser 5, 5, "explorateur", 1
  helpers.assertTrue #relief\calculer_coups! > 0, "un special par relief existe"
  helpers.assertTrue relief\a_un_coup!, "le special est trouve malgre le relief"

-- Même chose sans aucun coup : la sentinelle bloquée du test de blocage,
-- cerclée de sentinelles ennemies plus hautes, ne peut ni bouger ni attaquer.
push helpers.runTest "traversal : a_un_coup! faux sur position totalement bloquee", ->
  jeu = Traversal.vide blocage_H!, 2
  jeu\poser 5, 5, "sentinelle", 2
  jeu\poser 4, 5, "sentinelle", 1
  jeu\poser 6, 5, "sentinelle", 1
  jeu\poser 5, 4, "sentinelle", 1
  jeu\poser 5, 6, "sentinelle", 1
  helpers.assertEqual #jeu\calculer_coups!, 0, "aucun coup recalcule"
  helpers.assertFalse jeu\a_un_coup!, "aucun coup selon le chemin rapide"

-- Contrat bg_search : fin! = nil en cours, sinon un score du point de vue du
-- camp au trait (bug trouve en scenario : `true > 0` plantait la recherche des
-- qu'elle atteignait une fin de partie).
push helpers.runTest "traversal : fin! suit le contrat de bg_search", ->
  hs = [[0 for x = 1, 10] for y = 1, 10]
  jeu = Traversal.vide hs, 1
  jeu\poser 5, 1, "sentinelle", 1
  jeu\poser 9, 9, "explorateur", 1
  jeu\poser 1, 5, "explorateur", 2
  helpers.assertTrue jeu\fin! == nil, "nil tant que la partie continue"
  s = trouver jeu\coups!, 5, 1, 5, 0, "sortie"
  jeu\jouer s
  helpers.assertEqual jeu\fin!, -Recherche.MAT, "le camp au trait (2) a perdu"
  jeu\annuler!
  -- La recherche atteint cette fin de partie sans planter et la choisit.
  c = Recherche.meilleur_coup jeu, {niveau: 3}
  helpers.assertEqual c.genre, "sortie", "la recherche joue une sortie gagnante"
  jeu\jouer c
  helpers.assertEqual jeu\fini!.vainqueur, 1, "et gagne"

-- Parties COMPLETES machine contre machine (bg_search des deux cotes) : la
-- recherche traverse des fins de partie, chaque partie se termine (au plus
-- 200 plis) sur un resultat valide, et le rejeu du journal redonne la meme
-- fin. C'est ce test qui manquait pour le contrat de fin! (cf. plus haut).
push helpers.runTest "traversal : parties completes machine contre machine", ->
  modes = {"plat", "plaines", "vallees", "montagnes"}
  for g = 1, 4
    jeu = Traversal.commencer {mode: modes[g], graine: 100 + g}
    n = 0
    while not jeu\fin!
      c = Recherche.meilleur_coup jeu, {niveau: 2, temps: 50}
      helpers.assertTrue c != nil, "un coup tant que la partie dure (#{modes[g]}, pli #{n})"
      jeu\jouer c
      n += 1
      helpers.assertTrue n <= 200, "au plus 200 plis"
    r = jeu\resultat!
    helpers.assertTrue r == "1-0" or r == "0-1" or r == "1/2-1/2", "resultat valide (#{r})"
    copie = Traversal.importer jeu\exporter!
    helpers.assertTrue copie\fin! != nil, "le rejeu redonne une partie finie"
    helpers.assertEqual copie\fini!.raison, jeu\fini!.raison, "meme raison de fin"
    print "    #{modes[g]} : #{n} plis, #{r}, #{jeu\fini!.raison}"

os.exit 1 if not helpers.report results
print "All tests passed"
