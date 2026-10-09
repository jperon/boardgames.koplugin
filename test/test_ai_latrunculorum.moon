helpers = require "test.helpers"
Recherche = require "search"
Ai = require "ai_latrunculorum"
jeu = require "latrunculorum"
import concat from table

results = {}
push = (v) -> results[#results + 1] = v

-- ---------------------------------------------------------------------------
-- Utilitaires : objets de jeu indépendants (le module `jeu` est un singleton).
-- ---------------------------------------------------------------------------

nouveau_jeu = ->
  j = setmetatable {}, __index: jeu
  j\commencer!
  j

copie_jeu = (j) ->
  o = setmetatable {}, __index: jeu
  o.plateau = [[v for v in *ligne] for ligne in *j.plateau]
  o.joueur = j.joueur
  o.phase = j.phase
  o.pieces_placed = {j.pieces_placed[1], j.pieces_placed[2]}
  o.captures = {j.captures[1], j.captures[2]}
  o.captured_to_remove = {j.captured_to_remove[1], j.captured_to_remove[2]}
  o.jumping_piece = j.jumping_piece and {j.jumping_piece[1], j.jumping_piece[2]} or nil
  o.last_move = nil
  o.captured_pieces = {}
  o

construire = (pieces, trait) ->
  j = setmetatable {}, __index: jeu
  j.plateau = [[0 for _ = 1, 8] for _ = 1, 8]
  for p in *pieces
    j.plateau[p[2]][p[1]] = p[3]
  j.joueur = trait
  j.phase = 2
  j.pieces_placed = {20, 20}
  j.captures = {0, 0}
  j.captured_to_remove = {0, 0}
  j.jumping_piece = nil
  j.last_move = nil
  j.captured_pieces = {}
  j

-- ---------------------------------------------------------------------------
-- Énumération des tours complets côté moteur de règles existant, par
-- simulation sur des copies via get_moves / get_jumps / placer (les mêmes
-- primitives que l'interface).
-- ---------------------------------------------------------------------------

clone_liste = (l) ->
  r = {}
  for e in *l
    r[#r + 1] = e
  r

seq_moteur = (j, depart, chemin, prises, out) ->
  return unless j.jumping_piece
  px, py = j.jumping_piece[1], j.jumping_piece[2]
  for m in *j\get_jumps(px, py)
    k = copie_jeu j
    ok = k\placer px, py, m[1], m[2]
    error "seq_moteur : coup invalide" unless ok
    c2 = clone_liste chemin
    c2[#c2 + 1] = {m[1], m[2]}
    if m.capture
      cap = {m.capture[1], m.capture[2]}
      p2 = clone_liste prises
      p2[#p2 + 1] = cap
      out[#out + 1] = {depart: depart, chemin: c2, prises: p2}
      seq_moteur k, depart, c2, p2, out
    else
      out[#out + 1] = {depart: depart, chemin: c2, prises: prises}

tours_moteur = (j) ->
  out = {}
  if j\is_placement_phase!
    for y = 1, 8
      for x = 1, 8
        out[#out + 1] = {x, y} if j.plateau[y][x] == 0
    return out
  for y = 1, 8
    for x = 1, 8
      if j.plateau[y][x] == j.joueur
        for m in *j\get_moves(x, y)
          if m.capture
            k = copie_jeu j
            ok = k\placer x, y, m[1], m[2]
            error "tours_moteur : coup invalide" unless ok
            cap = {m.capture[1], m.capture[2]}
            out[#out + 1] = {depart: {x, y}, chemin: {{m[1], m[2]}}, prises: {cap}}
            seq_moteur k, {x, y}, {{m[1], m[2]}}, {cap}, out
          else
            out[#out + 1] = {depart: {x, y}, chemin: {{m[1], m[2]}}, prises: {}}
  out

cle = (tour) ->
  if tour.depart
    parts = {}
    for s in *tour.chemin
      parts[#parts + 1] = "#{s[1]},#{s[2]}"
    pr = {}
    for p in *tour.prises
      pr[#pr + 1] = "#{p[1]},#{p[2]}"
    "#{tour.depart[1]},#{tour.depart[2]}|#{concat parts, "-"}|#{concat pr, "-"}"
  else
    "p:#{tour[1]},#{tour[2]}"

ens = (liste) ->
  d = {}
  for e in *liste
    d[cle e] = true
  d

compter = (d) ->
  n = 0
  n += 1 for _ in pairs d
  n

comparer = (sa, sj, ctx) ->
  helpers.assertEqual compter(sa), compter(sj), "#{ctx}: #{compter(sa)} coups adaptateur vs #{compter(sj)} moteur"
  for k in pairs sa
    helpers.assertTrue sj[k], "#{ctx}: coup absent du moteur #{k}"
  for k in pairs sj
    helpers.assertTrue sa[k], "#{ctx}: coup en trop côté adaptateur #{k}"

appliquer_moteur = (j, tour) ->
  px, py = tour.depart[1], tour.depart[2]
  for s in *tour.chemin
    ok = j\placer px, py, s[1], s[2]
    error "appliquer_moteur : coup invalide" unless ok
    px, py = s[1], s[2]
  j\end_jump_sequence! if j.jumping_piece
  true

meme_etat = (a, j) ->
  return false unless a.trait == j.joueur
  return false unless a.phase == j.phase
  return false unless a.pieces_placed[1] == j.pieces_placed[1]
  return false unless a.pieces_placed[2] == j.pieces_placed[2]
  return false if j.jumping_piece
  for y = 1, 8
    for x = 1, 8
      return false unless a.b[(y - 1) * 8 + x] == j.plateau[y][x]
  true

meme_snapshot = (s, a) ->
  return false unless s.trait == a.trait
  return false unless s.phase == a.phase
  return false unless s.h1 == a.h1 and s.h2 == a.h2
  return false unless s.pp[1] == a.pieces_placed[1] and s.pp[2] == a.pieces_placed[2]
  for i = 1, 64
    return false unless s.b[i] == a.b[i]
  true

-- ---------------------------------------------------------------------------
-- Test différentiel : 100 parties aléatoires (placement puis déplacement).
-- À chaque trait, l'ensemble des coups de l'adaptateur égale celui du moteur ;
-- après avoir joué le même coup des deux côtés, les états sont identiques.
-- ---------------------------------------------------------------------------

push helpers.runTest "latrunculorum : différentiel 100 parties aléatoires", ->
  for graine = 1, 100
    math.randomseed graine * 7919 + 13
    j = nouveau_jeu!
    a = Ai.depuis_jeu j
    for ply = 1, 300
      ctx = "graine #{graine} ply #{ply}"
      comparer ens(a\coups!), ens(tours_moteur j), ctx
      if a.phase == 2
        over, winner = j\game_over!
        f = a\fin!
        if over
          att = (winner == a.trait) and 1000000 or -1000000
          helpers.assertEqual f, att, "#{ctx}: fin incohérente"
        else
          helpers.assertFalse f, "#{ctx}: fin prématurée"
      break if a\fin!
      tours = a\coups!
      helpers.assertTrue #tours > 0, "#{ctx}: aucun coup sans fin"
      tour = tours[math.random #tours]
      -- aller-retour : jouer puis annuler restaure exactement l'état
      snap = a\instantane!
      a\jouer tour
      a\annuler!
      helpers.assertTrue meme_snapshot(snap, a), "#{ctx}: annulation inexacte"
      -- coup effectif
      phase_avant = a.phase
      a\jouer tour
      if phase_avant == 1
        j\placer_piece_phase1 tour[1], tour[2]
      else
        appliquer_moteur j, tour
      helpers.assertTrue meme_etat(a, j), "#{ctx}: états divergents"
      -- le hachage incrémental doit coïncider avec un recalcul complet
      h1, h2 = a\hachage!
      a\recalculer_hachage!
      rh1, rh2 = a\hachage!
      helpers.assertTrue h1 == rh1 and h2 == rh2, "#{ctx}: hachage incrémental incohérent"

-- ---------------------------------------------------------------------------
-- Positions construites.
-- ---------------------------------------------------------------------------

push helpers.runTest "latrunculorum : saut obligatoire (capture forcée)", ->
  -- (1,1) blanc peut aller en (1,3) en sautant (1,2) noir ; un mouvement simple
  -- existe aussi mais doit être supprimé (get_moves l.163-169).
  j = construire({{1, 1, 1}, {8, 8, 1}, {1, 2, 2}, {7, 8, 2}}, 1)
  a = Ai.depuis_jeu j
  comparer ens(a\coups!), ens(tours_moteur j), "saut obligatoire"
  for c in *a\coups!
    if c.depart and c.depart[1] == 1 and c.depart[2] == 1
      helpers.assertTrue #c.prises > 0, "un saut de (1,1) doit capturer"
      helpers.assertEqual c.chemin[1][1], 1, "atterrissage x"
      helpers.assertEqual c.chemin[1][2], 3, "atterrissage y"

push helpers.runTest "latrunculorum : enchaînement de sauts", ->
  -- blanc (1,1) saute (1,2) en (1,3), puis (1,4) en (1,5) : deux captures.
  j = construire({{1, 1, 1}, {8, 8, 1}, {1, 2, 2}, {1, 4, 2}, {7, 8, 2}}, 1)
  a = Ai.depuis_jeu j
  comparer ens(a\coups!), ens(tours_moteur j), "enchaînement"
  trouve = false
  for c in *a\coups!
    if c.depart and c.depart[1] == 1 and c.depart[2] == 1 and #c.prises == 2
      trouve = true
      helpers.assertEqual c.chemin[2][2], 5, "second atterrissage"
  helpers.assertTrue trouve, "l'enchaînement de deux sauts doit être généré"

push helpers.runTest "latrunculorum : capture par encadrement", ->
  -- blanc déplace (4,6)->(4,5) ; (4,4) noir se retrouve encadré par (4,3) et (4,5).
  j = construire({{4, 3, 1}, {4, 6, 1}, {8, 8, 1}, {4, 4, 2}, {8, 1, 2}, {1, 8, 2}}, 1)
  a = Ai.depuis_jeu j
  comparer ens(a\coups!), ens(tours_moteur j), "encadrement"
  tours = a\coups!
  tour = nil
  for c in *tours
    if c.depart and c.depart[1] == 4 and c.depart[2] == 6 and c.chemin[1][1] == 4 and c.chemin[1][2] == 5
      tour = c
  helpers.assertTrue tour != nil, "le déplacement (4,6)->(4,5) doit être proposé"
  a\jouer tour
  appliquer_moteur j, tour
  -- Le moteur marque une pièce noire prise par les blancs opponent+10 avec
  -- opponent = 3 - joueur = 2, donc 12 (remove_captured_pieces l.237-240) ;
  -- count_pieces l.71-74 ne compte que 11 (blanc pris) et 22 — 12 n'est donc
  -- pas recompté, comportement reproduit tel quel.
  helpers.assertEqual a.b[(4 - 1) * 8 + 4], 12, "l'adaptateur doit marquer (4,4) prise (12)"
  helpers.assertEqual j.plateau[4][4], 12, "le moteur doit marquer (4,4) prise (12)"
  helpers.assertTrue meme_etat(a, j), "états divergents après encadrement"

-- ---------------------------------------------------------------------------
-- vers_clics : suite de clics à rejouer par l'interface.
-- ---------------------------------------------------------------------------

push helpers.runTest "latrunculorum : vers_clics", ->
  j = construire({{1, 1, 1}, {8, 8, 1}, {1, 2, 2}, {1, 4, 2}, {7, 8, 2}}, 1)
  a = Ai.depuis_jeu j
  c = nil
  for x in *a\coups!
    c = x if x.depart and #x.prises == 2
  helpers.assertTrue c != nil, "séquence à deux prises attendue"
  clics = a\vers_clics c
  helpers.assertEqual #clics, 1 + #c.chemin, "un clic de départ plus un par saut"
  helpers.assertEqual clics[1][1], 1, "départ x"
  helpers.assertEqual clics[1][2], 1, "départ y"
  j2 = nouveau_jeu!
  a2 = Ai.depuis_jeu j2
  clics2 = a2\vers_clics {3, 4}
  helpers.assertEqual #clics2, 1, "placement : un seul clic"
  helpers.assertEqual clics2[1][1], 3, "case x"
  helpers.assertEqual clics2[1][2], 4, "case y"

-- ---------------------------------------------------------------------------
-- Force : niveau 5 bat niveau 1 (≥ 4/6, couleurs alternées, graine fixe).
-- ---------------------------------------------------------------------------

push helpers.runTest "latrunculorum : niveau 5 bat niveau 1 (>= 4/6)", ->
  math.randomseed 20261010
  gagne5 = 0
  for partie = 1, 6
    j = nouveau_jeu!
    a = Ai.depuis_jeu j
    niv = {}
    if partie % 2 == 1
      niv[1], niv[2] = 5, 1
    else
      niv[1], niv[2] = 1, 5
    id5 = niv[1] == 5 and 1 or 2
    for ply = 1, 600
      f = a\fin!
      if f
        gagnant = f > 0 and a.trait or 3 - a.trait
        gagne5 += 1 if gagnant == id5
        break
      c = Recherche.meilleur_coup a, niveau: niv[a.trait]
      if not c
        break
      a\jouer c
  print "  (niveau 5 gagne #{gagne5}/6)"
  helpers.assertTrue gagne5 >= 4, "niveau 5 gagne seulement #{gagne5}/6"

os.exit 1 if not helpers.report results
print "All tests passed"
