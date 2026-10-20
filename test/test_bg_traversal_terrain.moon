helpers = require "test.helpers"
Terrain = require "bg_traversal_terrain"

results = {}
push = (v) -> results[#results + 1] = v

-- déterminisme
push helpers.runTest "determinisme", ->
  for mode in *{"plat", "plaines", "vallees", "montagnes", "everest", "mariana"}
    g = 12345
    h1, m1 = Terrain.generer mode, g
    h2, m2 = Terrain.generer mode, g
    helpers.assertEqual m1, m2
    for y = 1, 10
      for x = 1, 10
        helpers.assertEqual h1[y][x], h2[y][x]

-- contraintes structurelles 200 graines par mode
for mode in *{"plaines", "vallees", "montagnes"}
  push helpers.runTest "structure "..mode, ->
    for seed = 1, 200
      h, mr = Terrain.generer mode, seed
      -- min 0 max <=16
      mn = 100
      mx = -1
      for y = 1, 10
        for x = 1, 10
          v = h[y][x]
          mn = v if v < mn
          mx = v if v > mx
      helpers.assertEqual mn, 0
      helpers.assertTrue mx <= 16
      -- aretes <=2
      for y = 1, 10
        for x = 1, 10
          if x < 10
            d = math.abs h[y][x+1] - h[y][x]
            helpers.assertTrue d <= 2
          if y < 10
            d = math.abs h[y+1][x] - h[y][x]
            helpers.assertTrue d <= 2

-- equite >=95%
for mode in *{"plaines", "vallees", "montagnes"}
  push helpers.runTest "equite "..mode, ->
    ok = 0
    total = 200
    for seed = 1, total
      h, _ = Terrain.generer mode, seed
      ok += 1 if Terrain.est_equitable h
    helpers.assertTrue ok / total >= 0.95, "eq #{ok}/#{total}"

-- carte manuelle equite
push helpers.runTest "equite manuelle", ->
  -- plat : equitable
  h = {}
  for y = 1, 10
    h[y] = {}
    for x = 1, 10
      h[y][x] = 0
  helpers.assertTrue Terrain.est_equitable h
  -- cas non equitable : everest (asymetrique? camps?) juste tester une fausse
  -- construire une carte tres asymetrique
  h2 = {}
  for y = 1, 10
    h2[y] = {}
    for x = 1, 10
      h2[y][x] = 0
  for x = 3, 8
    h2[10][x] = 16
  helpers.assertFalse Terrain.est_equitable h2

-- Cibles officielles par mode (spec §4, tableau des cibles) : `max` et
-- `centre_bord` sont des bornes PAR CARTE (au plus 5 % de cartes hors
-- bornes sur 200 graines), `plat` et `pente2` des bornes sur la MOYENNE.
CIBLES = {
  plaines: {max_lo: 4, max_hi: 8, plat_lo: 0.40, plat_hi: 0.60, pente2_lo: 0.05, pente2_hi: 0.20, cb_lo: -1.5, cb_hi: 0.5}
  vallees: {max_lo: 7, max_hi: 11, plat_lo: 0.15, plat_hi: 0.35, pente2_lo: 0.25, pente2_hi: 0.45, cb_lo: -3.5, cb_hi: -0.5}
  montagnes: {max_lo: 7, max_hi: 10, plat_lo: 0.12, plat_hi: 0.30, pente2_lo: 0.28, pente2_hi: 0.48, cb_lo: 1.5, cb_hi: 4.5}
}

-- cibles par mode : VRAIES assertions (le test échoue si une moyenne est
-- hors bornes ou si plus de 5 % des cartes sont hors bornes par carte).
for mode in *{"plaines", "vallees", "montagnes"}
  push helpers.runTest "cibles "..mode, ->
    cible = CIBLES[mode]
    n = 200
    hors_max = 0
    hors_cb = 0
    somme_plat = 0
    somme_pente2 = 0
    for seed = 1, n
      h, _ = Terrain.generer mode, seed
      st = Terrain.stats h
      hors_max += 1 if st.max < cible.max_lo or st.max > cible.max_hi
      hors_cb += 1 if st.centre_bord < cible.cb_lo or st.centre_bord > cible.cb_hi
      somme_plat += st.plat
      somme_pente2 += st.pente2
    helpers.assertTrue hors_max / n <= 0.05, "max hors bornes : #{hors_max}/#{n} cartes"
    helpers.assertTrue hors_cb / n <= 0.05, "centre-bord hors bornes : #{hors_cb}/#{n} cartes"
    plat_moy = somme_plat / n
    pente2_moy = somme_pente2 / n
    helpers.assertTrue plat_moy >= cible.plat_lo and plat_moy <= cible.plat_hi, "plat moyen #{plat_moy} hors [#{cible.plat_lo}, #{cible.plat_hi}]"
    helpers.assertTrue pente2_moy >= cible.pente2_lo and pente2_moy <= cible.pente2_hi, "pente2 moyenne #{pente2_moy} hors [#{cible.pente2_lo}, #{cible.pente2_hi}]"

-- everest/mariana exacts
push helpers.runTest "everest", ->
  h, mr = Terrain.generer "everest", 1
  helpers.assertEqual mr, "everest"
  -- coins 0
  helpers.assertEqual h[1][1], 0
  helpers.assertEqual h[1][10], 0
  helpers.assertEqual h[10][1], 0
  helpers.assertEqual h[10][10], 0
  -- centre 16
  helpers.assertEqual h[5][5], 16
  helpers.assertEqual h[6][6], 16

push helpers.runTest "mariana", ->
  h, mr = Terrain.generer "mariana", 1
  helpers.assertEqual mr, "mariana"
  helpers.assertEqual h[1][1], 16
  helpers.assertEqual h[5][5], 0

-- vers_texte / depuis_texte aller-retour
push helpers.runTest "texte aller-retour", ->
  h, _ = Terrain.generer "plaines", 42
  t = Terrain.vers_texte h
  h2, err = Terrain.depuis_texte t
  helpers.assertTrue h2 != nil
  for y = 1, 10
    for x = 1, 10
      helpers.assertEqual h[y][x], h2[y][x]

push helpers.runTest "texte 100 chars", ->
  h, _ = Terrain.generer "plaines", 7
  t = Terrain.vers_texte h
  t2 = t\gsub "\n", ""
  h2, err = Terrain.depuis_texte t2
  helpers.assertTrue h2 != nil

push helpers.runTest "texte invalide", ->
  h, err = Terrain.depuis_texte "zzz"
  helpers.assertTrue h == nil
  helpers.assertTrue err != nil

-- aleatoire resout vers 3 modes
push helpers.runTest "aleatoire", ->
  modes = {}
  for seed = 1, 60
    _, mr = Terrain.generer "aleatoire", seed
    modes[mr] = true
  helpers.assertTrue modes.plaines
  helpers.assertTrue modes.vallees
  helpers.assertTrue modes.montagnes

helpers.report results