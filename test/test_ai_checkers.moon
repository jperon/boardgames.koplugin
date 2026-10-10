helpers = require "test.helpers"
CheckersEngine = require "bg_checkers"
Recherche = require "bg_search"
AiCheckers = require "ai_checkers"
import concat, sort from table

MAT = 1000000
results = {}
push = (v) -> results[#results + 1] = v

-- La sérialisation de checkers.moon ne conserve pas active_piece (prises
-- multiples en cours) : on le reconstruit après deserialize pour disposer
-- d'une copie fidèle à mi-enchaînement. La liste des coups est ensuite
-- déduite en pilotant l'APIs de Checkers (select_piece / move).
clone = (eng) ->
  c = CheckersEngine board_size: eng.board_size, king_flying: eng.king_flying, pawn_captures_backward: eng.pawn_captures_backward
  c\deserialize eng\serialize!
  if eng.active_piece
    c.active_piece = c.selected
    c\calculate_valid_moves!
  c

canon = (coup) ->
  parts = {}
  parts[1] = "#{coup.depart[1]},#{coup.depart[2]}"
  for p in *coup.chemin
    parts[#parts + 1] = "[#{p[1]},#{p[2]}]"
  s = concat parts, ">"
  if #coup.prises > 0
    ps = {}
    for q in *coup.prises
      ps[#ps + 1] = "x#{q[1]},#{q[2]}"
    s ..= "/" .. concat ps, ","
  s

ensemble = (coups) ->
  t = [canon c for c in *coups]
  sort t
  t

ref_rec = (eng, depart, chemin, prises, res) ->
  moves = eng\get_possible_moves_for_selected!
  for m in *moves
    c = clone eng
    c\move m.dest[1], m.dest[2]
    nc = [p for p in *chemin]
    nc[#nc + 1] = m.dest
    np = [q for q in *prises]
    np[#np + 1] = m.capture if m.capture
    if c.active_piece
      ref_rec c, depart, nc, np, res
    else
      res[#res + 1] = {depart: depart, chemin: nc, prises: np}

ref_coups = (eng) ->
  res = {}
  for p in *eng\get_player_pieces(eng.turn)
    {px, py} = p
    e0 = clone eng
    if e0\select_piece px, py
      ref_rec e0, {px, py}, {}, {}, res
  res

compare_plateaux = (j, eng) ->
  n = j.N
  for y = 1, n
    for x = 1, n
      pe = eng.board[y][x]
      ce = (pe and pe\type!) or 0
      helpers.assertEqual j.c[(y - 1) * n + x], ce, "plateau #{x},#{y}"

jouer_moteur = (eng, coup) ->
  eng\select_piece coup.depart[1], coup.depart[2]
  for hop in *coup.chemin
    eng\move hop[1], hop[2]

partie_differentielle = (n, graine) ->
  math.randomseed graine
  eng = CheckersEngine board_size: n
  j = AiCheckers.nouveau taille: n
  tour = 0
  while tour < 400
    tour += 1
    mc = j\coups!
    me = ref_coups eng
    helpers.assertEqual (concat ensemble(mc), "|"), (concat ensemble(me), "|"), "coups taille #{n} tour #{tour}"
    helpers.assertEqual (j\fin! == nil), (#mc > 0), "fin coherente taille #{n} tour #{tour}"
    break if #mc == 0
    coup = mc[math.random #mc]
    cs = canon coup
    em = nil
    for m in *me
      em = m if canon(m) == cs
    helpers.assertTrue em != nil, "coup moteur introuvable #{cs}"
    jouer_moteur eng, em
    j\jouer coup
    compare_plateaux j, eng
    helpers.assertEqual j.trait, eng.turn, "trait taille #{n} tour #{tour}"
  if #(j\coups!) == 0
    helpers.assertEqual j\fin!, -MAT, "fin taille #{n}"
    helpers.assertEqual eng.winner, 3 - eng.turn, "gagnant moteur taille #{n}"
  tour

aller_retour = (n, graine) ->
  math.randomseed graine
  j = AiCheckers.nouveau taille: n
  for tour = 1, 200
    mc = j\coups!
    break if #mc == 0
    coup = mc[math.random #mc]
    avant = [v for v in *j.c]
    h1, h2 = j\hachage!
    t = j.trait
    j\jouer coup
    j\annuler!
    helpers.assertEqual j.h1, h1, "h1 restaure"
    helpers.assertEqual j.h2, h2, "h2 restaure"
    helpers.assertEqual j.trait, t, "trait restaure"
    for i = 1, n * n
      helpers.assertEqual j.c[i], avant[i], "case #{i} restaure"
    j\jouer coup

depuis_codes = (n, pieces, trait) ->
  eng = CheckersEngine board_size: n
  for y = 1, n
    for x = 1, n
      eng.board[y][x] = nil
  for spec in *pieces
    eng\set_piece spec[1], spec[2], spec[3]
  eng.turn = trait or 1
  eng.winner = nil
  eng.selected = nil
  eng.active_piece = nil
  eng\calculate_valid_moves!
  AiCheckers.depuis_jeu eng

jouer_partie = (niveau_blanc, niveau_noir) ->
  j = AiCheckers.nouveau taille: 8
  for _ = 1, 300
    if j\fin!
      return if j.trait == 1 then niveau_noir else niveau_blanc
    niveau = if j.trait == 1 then niveau_blanc else niveau_noir
    coup = Recherche.meilleur_coup j, niveau: niveau
    return 0 if not coup
    j\jouer coup
  0

push helpers.runTest "différentiel 8x8 : 100 parties aléatoires", ->
  for g = 1, 100
    partie_differentielle 8, 80000 + g

push helpers.runTest "différentiel 10x10 : 100 parties aléatoires", ->
  for g = 1, 100
    partie_differentielle 10, 100000 + g

push helpers.runTest "aller-retour jouer/annuler (8x8 et 10x10)", ->
  aller_retour 8, 42
  aller_retour 10, 43

push helpers.runTest "prise obligatoire : seules les prises sont proposées", ->
  j = depuis_codes 8, {{2,3,1},{3,2,2},{5,8,1}}, 1
  coups = j\coups!
  helpers.assertTrue #coups > 0, "au moins un coup"
  for c in *coups
    helpers.assertTrue #c.prises > 0, "tous des prises"

push helpers.runTest "prise arrière du pion : 10x10 oui, 8x8 non", ->
  j8 = depuis_codes 8, {{5,4,1},{4,5,2}}, 1
  for c in *j8\coups!
    for q in *c.prises
      helpers.assertFalse (q[1] == 4 and q[2] == 5), "pas de prise arriere en 8x8"
  j10 = depuis_codes 10, {{5,4,1},{4,5,2}}, 1
  trouve = false
  for c in *j10\coups!
    for q in *c.prises
      trouve = true if q[1] == 4 and q[2] == 5
  helpers.assertTrue trouve, "prise arriere en 10x10"

push helpers.runTest "dame volante : 10x10 oui, 8x8 non", ->
  j8 = depuis_codes 8, {{1,2,3},{4,5,2}}, 1
  for c in *j8\coups!
    for q in *c.prises
      helpers.assertFalse (q[1] == 4 and q[2] == 5), "dame non volante 8x8"
  j10 = depuis_codes 10, {{1,2,3},{4,5,2}}, 1
  trouve = false
  for c in *j10\coups!
    for q in *c.prises
      trouve = true if q[1] == 4 and q[2] == 5
  helpers.assertTrue trouve, "dame volante 10x10"

push helpers.runTest "pion passant la ligne de promotion sans s'arrêter reste pion", ->
  j = depuis_codes 10, {{4,3,1},{5,2,2},{7,2,2}}, 1
  trouve = nil
  for c in *j\coups!
    trouve = c if #c.chemin == 2
  helpers.assertTrue trouve != nil, "enchainement trouve"
  helpers.assertEqual trouve.chemin[1][1], 6, "1re etape x"
  helpers.assertEqual trouve.chemin[1][2], 1, "1re etape y"
  helpers.assertEqual trouve.chemin[2][1], 8, "2e etape x"
  helpers.assertEqual trouve.chemin[2][2], 3, "2e etape y"
  j\jouer trouve
  helpers.assertEqual j.c[2 * 10 + 8], 1, "reste pion"
  j\annuler!
  helpers.assertEqual j.c[2 * 10 + 8], 0, "annulation promotion"

push helpers.runTest "fin : joueur sans coup = -MAT", ->
  j = depuis_codes 8, {{1,8,1},{2,7,2},{3,6,2}}, 1
  helpers.assertEqual #j\coups!, 0, "aucun coup"
  helpers.assertEqual j\fin!, -MAT, "perdant"

push helpers.runTest "force : niveau 6 bat niveau 1 (4/6)", ->
  math.randomseed 20261010
  victoires = 0
  for g = 1, 6
    v = if g % 2 == 1 then jouer_partie 6, 1 else jouer_partie 1, 6
    victoires += 1 if v == 6
  helpers.assertTrue victoires >= 4, "niveau 6 gagne #{victoires}/6"

os.exit 1 if not helpers.report results
print "All tests passed"
