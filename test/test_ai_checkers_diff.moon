-- test/test_ai_checkers_diff.moon
-- Différentiel ai_checkers (nouveau) contre l'oracle gelé test.ai_checkers_ref :
-- 500 parties aléatoires à graine fixe (250 en 8x8, 250 en 10x10).
-- À chaque trait : ensemble de coups identique, fin! identique, évaluation
-- identique (tolérance zéro), coups tactiques identiques, mobilités
-- identiques, hachage identique ; aller-retour jouer/annuler exact sur le
-- nouveau (plateau et hachage) ; plateaux et hachages identiques après le
-- même coup joué sur les deux adaptateurs.
helpers = require "test.helpers"
Nouveau = require "ai_checkers"
Ref = require "test.ai_checkers_ref"
import concat, sort from table

MAT = 1000000
results = {}
push = (v) -> results[#results + 1] = v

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
  concat t, "|"

partie = (n, graine, max_tours) ->
  math.randomseed graine
  j = Nouveau.nouveau taille: n
  r = Ref.nouveau taille: n
  tour = 0
  tag = ""
  while tour < max_tours
    tour += 1
    tag = "taille #{n} graine #{graine} tour #{tour}"
    cj = j\coups!
    cr = r\coups!
    helpers.assertEqual ensemble(cj), ensemble(cr), "coups #{tag}"
    helpers.assertEqual j\fin!, r\fin!, "fin #{tag}"
    helpers.assertEqual (j\fin! == nil), (#cj > 0), "fin/coherence #{tag}"
    helpers.assertEqual j\evaluer!, r\evaluer!, "eval #{tag}"
    helpers.assertEqual ensemble(j\coups_tactiques!), ensemble(r\coups_tactiques!), "tactiques #{tag}"
    helpers.assertEqual j\mobilite(1), r\mobilite(1), "mobilite blanche #{tag}"
    helpers.assertEqual j\mobilite(2), r\mobilite(2), "mobilite noire #{tag}"
    h1j, h2j = j\hachage!
    h1r, h2r = r\hachage!
    helpers.assertEqual h1j, h1r, "h1 #{tag}"
    helpers.assertEqual h2j, h2r, "h2 #{tag}"
    break if #cj == 0
    -- aller-retour exact sur le nouveau : plateau, hachage, trait
    avant = [v for v in *j.c]
    at, ah1, ah2 = j.trait, h1j, h2j
    coup = cj[math.random #cj]
    j\jouer coup
    j\annuler!
    helpers.assertEqual j.trait, at, "aller-retour trait #{tag}"
    helpers.assertEqual j.h1, ah1, "aller-retour h1 #{tag}"
    helpers.assertEqual j.h2, ah2, "aller-retour h2 #{tag}"
    for i = 1, n * n
      helpers.assertEqual j.c[i], avant[i], "aller-retour case #{i} #{tag}"
    -- même coup joué sur les deux : plateaux identiques
    cs = canon coup
    em = nil
    for m in *cr
      em = m if canon(m) == cs
    helpers.assertTrue em != nil, "coup ref introuvable #{cs}"
    j\jouer coup
    r\jouer em
    for i = 1, n * n
      helpers.assertEqual j.c[i], r.c[i], "apres coup case #{i} #{tag}"
    helpers.assertEqual j.trait, r.trait, "trait #{tag}"
    hj1, hj2 = j\hachage!
    hr1, hr2 = r\hachage!
    helpers.assertEqual hj1, hr1, "h1 apres #{tag}"
    helpers.assertEqual hj2, hr2, "h2 apres #{tag}"
  if #(j\coups!) == 0
    helpers.assertEqual j\fin!, -MAT, "fin de partie #{tag}"
    helpers.assertEqual r\fin!, -MAT, "fin de partie ref #{tag}"
  tour

push helpers.runTest "différentiel oracle : 500 parties (250 8x8 + 250 10x10, graines fixes)", ->
  total = 0
  for g = 1, 250
    total += partie 8, 510000 + g, 300
  for g = 1, 250
    total += partie 10, 610000 + g, 300
  print "\n  #{total} tours verifies"

os.exit 1 if not helpers.report results
print "All tests passed"
