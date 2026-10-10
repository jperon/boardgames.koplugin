-- Tests de l'adaptateur othello (ai_othello) contre le module de règles bg_othello.moon.
helpers = require "test.helpers"
AiOthello = require "ai_othello"
Othello = require "bg_othello"
Recherche = require "bg_search"
import concat from table

results = {}
push = (v) -> results[#results + 1] = v

-- Objet de référence indépendant (le module othello est un singleton en UI).
nouveau_ref = ->
  ref = setmetatable({}, {__index: Othello})
  ref\commencer!
  ref

-- Ensemble des coups légaux de `joueur` déduit de othello.verifier_coup (l.71-90).
mouvements_ref = (plateau, joueur) ->
  vu = setmetatable({plateau: plateau, joueur: joueur}, {__index: Othello})
  m = {}
  for y = 1, 8
    for x = 1, 8
      if vu\verifier_coup x, y
        m[#m + 1] = (y - 1) * 8 + x
  m

-- Perft : nombre de feuilles à profondeur d, la passe (coup 0) comptant comme un coup.
perft = (j, d) ->
  return 1 if d == 0
  coups = j\coups!
  return 1 if #coups == 0
  total = 0
  for c in *coups
    j\jouer c
    total += perft j, d - 1
    j\annuler!
  total

verifier_egalite = (ref, jeu, contexte) ->
  if ref.joueur != jeu.trait
    error "#{contexte} : trait #{jeu.trait}, attendu #{ref.joueur}"
  for y = 1, 8
    for x = 1, 8
      v = jeu.c[(y - 1) * 8 + x]
      if ref.plateau[y][x] != v
        error "#{contexte} : case (#{x},#{y}) = #{v}, attendu #{ref.plateau[y][x]}"
  true

coup_dans = (coups, c) ->
  for x in *coups
    return true if x == c
  false

-- Décompte réel des pions sur le plateau plat, pour contrôler les compteurs incrémentaux.
compter = (c) ->
  n1, n2 = 0, 0
  for i = 1, 64
    n1 += 1 if c[i] == 1
    n2 += 1 if c[i] == 2
  n1, n2

push helpers.runTest "othello : perft position initiale, profondeurs 1 à 5", ->
  j = AiOthello.depuis_plateau nouveau_ref!.plateau, 2
  attendus = {4, 12, 56, 244, 1396}
  for d = 1, 5
    helpers.assertEqual perft(j, d), attendus[d], "perft profondeur #{d}"

push helpers.runTest "othello : fin! sur plateau plein = écart de pions", ->
  plein = {}
  for y = 1, 8
    ligne = {}
    for x = 1, 8
      ligne[x] = y <= 4 and 1 or 2
    plein[y] = ligne
  j = AiOthello.depuis_plateau plein, 1
  helpers.assertEqual #j\coups!, 0, "aucun coup possible sur plateau plein"
  helpers.assertEqual j\fin!, 0, "32-32 = nul"
  helpers.assertEqual AiOthello.depuis_plateau(plein, 2)\fin!, 0, "32-32 = nul (joueur 2)"
  plein[5][1] = 1
  helpers.assertEqual AiOthello.depuis_plateau(plein, 1)\fin!, AiOthello.MAT, "33-31 = victoire joueur 1"
  helpers.assertEqual AiOthello.depuis_plateau(plein, 2)\fin!, -AiOthello.MAT, "33-31 = défaite joueur 2"

push helpers.runTest "othello : différentiel 200 parties aléatoires (coups, plateaux, trait)", ->
  math.randomseed 20261010
  for partie = 1, 200
    ref = nouveau_ref!
    jeu = AiOthello.depuis_plateau ref.plateau, ref.joueur
    plies = 0
    while true
      plies += 1
      error "partie #{partie} : plus de 200 plis" if plies > 200
      attendus = mouvements_ref ref.plateau, ref.joueur
      coups = jeu\coups!
      reel = [c for c in *coups when c != 0]
      if #reel != #attendus
        error "partie #{partie} pli #{plies} : #{#reel} coups adaptateur, #{#attendus} attendus"
      ref_set = {}
      for m in *attendus
        ref_set[m] = true
      for c in *reel
        if not ref_set[c]
          error "partie #{partie} pli #{plies} : coup #{c} inconnu du module othello"
      if #attendus == 0
        adv = mouvements_ref ref.plateau, 3 - ref.joueur
        if #adv > 0
          if #coups != 1 or coups[1] != 0
            error "partie #{partie} pli #{plies} : passe attendue, coups = #{concat [tostring c for c in *coups], ','}"
        else
          if #coups != 0
            error "partie #{partie} pli #{plies} : partie finie attendue (coups = #{concat [tostring c for c in *coups], ','})"
          verifier_egalite ref, jeu, "partie #{partie} fin de partie"
          -- fin! doit valoir MAT/-MAT/0 selon l'écart de pions réel, du point de vue du trait
          n1, n2 = compter jeu.c
          attendu = if n1 > n2
            jeu.trait == 1 and AiOthello.MAT or -AiOthello.MAT
          elseif n1 < n2
            jeu.trait == 2 and AiOthello.MAT or -AiOthello.MAT
          else
            0
          helpers.assertEqual jeu\fin!, attendu, "partie #{partie} : fin! en fin de partie (#{n1}-#{n2})"
          break
      c = coups[math.random #coups]
      if c == 0
        ref\passer!
        jeu\jouer 0
      else
        x, y = jeu\vers_xy c
        ref\placer x, y
        jeu\jouer c
      verifier_egalite ref, jeu, "partie #{partie} pli #{plies}"

push helpers.runTest "othello : annulation jouer/annuler exacte (plateau et hachage)", ->
  math.randomseed 4242
  ref = nouveau_ref!
  jeu = AiOthello.depuis_plateau ref.plateau, ref.joueur
  while true
    coups = jeu\coups!
    break if #coups == 0
    c = coups[math.random #coups]
    c0 = [v for v in *jeu.c]
    h1, h2, t0 = jeu.h1, jeu.h2, jeu.trait
    k1, k2 = compter c0
    jeu\jouer c
    n1, n2 = compter jeu.c
    if jeu.n[1] != n1 or jeu.n[2] != n2
      error "compteurs de pions incohérents après le coup #{c} : #{jeu.n[1]}-#{jeu.n[2]}, attendu #{n1}-#{n2}"
    jeu\annuler!
    if jeu.n[1] != k1 or jeu.n[2] != k2
      error "compteurs de pions non restaurés après annulation du coup #{c}"
    if jeu.trait != t0
      error "trait non restauré après annulation du coup #{c}"
    if jeu.h1 != h1 or jeu.h2 != h2
      error "hachage non restauré après annulation du coup #{c}"
    for i = 1, 64
      if jeu.c[i] != c0[i]
        error "plateau non restauré après annulation du coup #{c} (case #{i})"
    jeu\jouer c
  true

push helpers.runTest "force : niveau 6 bat niveau 1 (au moins 4 victoires sur 6)", ->
  math.randomseed 314159
  victoires = 0
  for partie = 1, 6
    ref = nouveau_ref!
    jeu = AiOthello.depuis_plateau ref.plateau, ref.joueur
    n6 = (partie % 2 == 1) and 2 or 1
    while true
      coups = jeu\coups!
      break if #coups == 0
      n = (jeu.trait == n6) and 6 or 1
      coup = Recherche.meilleur_coup jeu, niveau: n
      helpers.assertTrue coup != nil, "partie #{partie} : aucun coup retourné"
      helpers.assertTrue coup_dans(coups, coup), "partie #{partie} : coup #{coup} hors de la liste des coups"
      jeu\jouer coup
    n1, n2 = 0, 0
    for i = 1, 64
      n1 += 1 if jeu.c[i] == 1
      n2 += 1 if jeu.c[i] == 2
    if (n6 == 1 and n1 > n2) or (n6 == 2 and n2 > n1)
      victoires += 1
  helpers.assertTrue victoires >= 4, "niveau 6 n'a gagné que #{victoires} partie(s) sur 6"

os.exit 1 if not helpers.report results
print "All tests passed"
