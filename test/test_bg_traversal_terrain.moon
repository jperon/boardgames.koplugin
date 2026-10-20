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

-- cibles par mode
for mode in *{"plaines", "vallees", "montagnes"}
  push helpers.runTest "cibles "..mode, ->
    maxs = {}
    plats = {}
    p2s = {}
    cbs = {}
    for seed = 1, 200
      h, _ = Terrain.generer mode, seed
      st = Terrain.stats h
      maxs[#maxs+1] = st.max
      plats[#plats+1] = st.plat
      p2s[#p2s+1] = st.pente2
      cbs[#cbs+1] = st.centre_bord
    -- moyennes
    avg = (t) ->
      s = 0
      for v in *t
        s += v
      s / #t
    amax_lo = math.min unpack maxs
    amax_hi = math.max unpack maxs
    print mode.." max min/moy/max = "..amax_lo.."/"..(math.floor(avg(maxs)*100)/100).."/"..amax_hi
    print mode.." plat moy = "..(math.floor(avg(plats)*1000)/1000)
    print mode.." pente2 moy = "..(math.floor(avg(p2s)*1000)/1000)
    print mode.." cb min/max = "..(math.floor(math.min(unpack(cbs))*100)/100).."/"..(math.floor(math.max(unpack(cbs))*100)/100)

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