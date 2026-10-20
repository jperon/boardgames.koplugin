local helpers = require("test.helpers")
local Terrain = require("bg_traversal_terrain")
local results = { }
local push
push = function(v)
  results[#results + 1] = v
end
push(helpers.runTest("determinisme", function()
  local _list_0 = {
    "plat",
    "plaines",
    "vallees",
    "montagnes",
    "everest",
    "mariana"
  }
  for _index_0 = 1, #_list_0 do
    local mode = _list_0[_index_0]
    local g = 12345
    local h1, m1 = Terrain.generer(mode, g)
    local h2, m2 = Terrain.generer(mode, g)
    helpers.assertEqual(m1, m2)
    for y = 1, 10 do
      for x = 1, 10 do
        helpers.assertEqual(h1[y][x], h2[y][x])
      end
    end
  end
end))
local _list_0 = {
  "plaines",
  "vallees",
  "montagnes"
}
for _index_0 = 1, #_list_0 do
  local mode = _list_0[_index_0]
  push(helpers.runTest("structure " .. mode, function()
    for seed = 1, 200 do
      local h, mr = Terrain.generer(mode, seed)
      local mn = 100
      local mx = -1
      for y = 1, 10 do
        for x = 1, 10 do
          local v = h[y][x]
          if v < mn then
            mn = v
          end
          if v > mx then
            mx = v
          end
        end
      end
      helpers.assertEqual(mn, 0)
      helpers.assertTrue(mx <= 16)
      for y = 1, 10 do
        for x = 1, 10 do
          if x < 10 then
            local d = math.abs(h[y][x + 1] - h[y][x])
            helpers.assertTrue(d <= 2)
          end
          if y < 10 then
            local d = math.abs(h[y + 1][x] - h[y][x])
            helpers.assertTrue(d <= 2)
          end
        end
      end
    end
  end))
end
local _list_1 = {
  "plaines",
  "vallees",
  "montagnes"
}
for _index_0 = 1, #_list_1 do
  local mode = _list_1[_index_0]
  push(helpers.runTest("equite " .. mode, function()
    local ok = 0
    local total = 200
    for seed = 1, total do
      local h, _ = Terrain.generer(mode, seed)
      if Terrain.est_equitable(h) then
        ok = ok + 1
      end
    end
    return helpers.assertTrue(ok / total >= 0.95, "eq " .. tostring(ok) .. "/" .. tostring(total))
  end))
end
push(helpers.runTest("equite manuelle", function()
  local h = { }
  for y = 1, 10 do
    h[y] = { }
    for x = 1, 10 do
      h[y][x] = 0
    end
  end
  helpers.assertTrue(Terrain.est_equitable(h))
  local h2 = { }
  for y = 1, 10 do
    h2[y] = { }
    for x = 1, 10 do
      h2[y][x] = 0
    end
  end
  for x = 3, 8 do
    h2[10][x] = 16
  end
  return helpers.assertFalse(Terrain.est_equitable(h2))
end))
local CIBLES = {
  plaines = {
    max_lo = 4,
    max_hi = 8,
    plat_lo = 0.40,
    plat_hi = 0.60,
    pente2_lo = 0.05,
    pente2_hi = 0.20,
    cb_lo = -1.5,
    cb_hi = 0.5
  },
  vallees = {
    max_lo = 7,
    max_hi = 11,
    plat_lo = 0.15,
    plat_hi = 0.35,
    pente2_lo = 0.25,
    pente2_hi = 0.45,
    cb_lo = -3.5,
    cb_hi = -0.5
  },
  montagnes = {
    max_lo = 7,
    max_hi = 10,
    plat_lo = 0.12,
    plat_hi = 0.30,
    pente2_lo = 0.28,
    pente2_hi = 0.48,
    cb_lo = 1.5,
    cb_hi = 4.5
  }
}
local _list_2 = {
  "plaines",
  "vallees",
  "montagnes"
}
for _index_0 = 1, #_list_2 do
  local mode = _list_2[_index_0]
  push(helpers.runTest("cibles " .. mode, function()
    local cible = CIBLES[mode]
    local n = 200
    local hors_max = 0
    local hors_cb = 0
    local somme_plat = 0
    local somme_pente2 = 0
    for seed = 1, n do
      local h, _ = Terrain.generer(mode, seed)
      local st = Terrain.stats(h)
      if st.max < cible.max_lo or st.max > cible.max_hi then
        hors_max = hors_max + 1
      end
      if st.centre_bord < cible.cb_lo or st.centre_bord > cible.cb_hi then
        hors_cb = hors_cb + 1
      end
      somme_plat = somme_plat + st.plat
      somme_pente2 = somme_pente2 + st.pente2
    end
    helpers.assertTrue(hors_max / n <= 0.05, "max hors bornes : " .. tostring(hors_max) .. "/" .. tostring(n) .. " cartes")
    helpers.assertTrue(hors_cb / n <= 0.05, "centre-bord hors bornes : " .. tostring(hors_cb) .. "/" .. tostring(n) .. " cartes")
    local plat_moy = somme_plat / n
    local pente2_moy = somme_pente2 / n
    helpers.assertTrue(plat_moy >= cible.plat_lo and plat_moy <= cible.plat_hi, "plat moyen " .. tostring(plat_moy) .. " hors [" .. tostring(cible.plat_lo) .. ", " .. tostring(cible.plat_hi) .. "]")
    return helpers.assertTrue(pente2_moy >= cible.pente2_lo and pente2_moy <= cible.pente2_hi, "pente2 moyenne " .. tostring(pente2_moy) .. " hors [" .. tostring(cible.pente2_lo) .. ", " .. tostring(cible.pente2_hi) .. "]")
  end))
end
push(helpers.runTest("everest", function()
  local h, mr = Terrain.generer("everest", 1)
  helpers.assertEqual(mr, "everest")
  helpers.assertEqual(h[1][1], 0)
  helpers.assertEqual(h[1][10], 0)
  helpers.assertEqual(h[10][1], 0)
  helpers.assertEqual(h[10][10], 0)
  helpers.assertEqual(h[5][5], 16)
  return helpers.assertEqual(h[6][6], 16)
end))
push(helpers.runTest("mariana", function()
  local h, mr = Terrain.generer("mariana", 1)
  helpers.assertEqual(mr, "mariana")
  helpers.assertEqual(h[1][1], 16)
  return helpers.assertEqual(h[5][5], 0)
end))
push(helpers.runTest("texte aller-retour", function()
  local h, _ = Terrain.generer("plaines", 42)
  local t = Terrain.vers_texte(h)
  local h2, err = Terrain.depuis_texte(t)
  helpers.assertTrue(h2 ~= nil)
  for y = 1, 10 do
    for x = 1, 10 do
      helpers.assertEqual(h[y][x], h2[y][x])
    end
  end
end))
push(helpers.runTest("texte 100 chars", function()
  local h, _ = Terrain.generer("plaines", 7)
  local t = Terrain.vers_texte(h)
  local t2 = t:gsub("\n", "")
  local h2, err = Terrain.depuis_texte(t2)
  return helpers.assertTrue(h2 ~= nil)
end))
push(helpers.runTest("texte invalide", function()
  local h, err = Terrain.depuis_texte("zzz")
  helpers.assertTrue(h == nil)
  return helpers.assertTrue(err ~= nil)
end))
push(helpers.runTest("aleatoire", function()
  local modes = { }
  for seed = 1, 60 do
    local _, mr = Terrain.generer("aleatoire", seed)
    modes[mr] = true
  end
  helpers.assertTrue(modes.plaines)
  helpers.assertTrue(modes.vallees)
  return helpers.assertTrue(modes.montagnes)
end))
return helpers.report(results)
