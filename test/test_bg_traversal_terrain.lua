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
local _list_2 = {
  "plaines",
  "vallees",
  "montagnes"
}
for _index_0 = 1, #_list_2 do
  local mode = _list_2[_index_0]
  push(helpers.runTest("cibles " .. mode, function()
    local maxs = { }
    local plats = { }
    local p2s = { }
    local cbs = { }
    for seed = 1, 200 do
      local h, _ = Terrain.generer(mode, seed)
      local st = Terrain.stats(h)
      maxs[#maxs + 1] = st.max
      plats[#plats + 1] = st.plat
      p2s[#p2s + 1] = st.pente2
      cbs[#cbs + 1] = st.centre_bord
    end
    local avg
    avg = function(t)
      local s = 0
      for _index_1 = 1, #t do
        local v = t[_index_1]
        s = s + v
      end
      return s / #t
    end
    local amax_lo = math.min(unpack(maxs))
    local amax_hi = math.max(unpack(maxs))
    print(mode .. " max min/moy/max = " .. amax_lo .. "/" .. (math.floor(avg(maxs) * 100) / 100) .. "/" .. amax_hi)
    print(mode .. " plat moy = " .. (math.floor(avg(plats) * 1000) / 1000))
    print(mode .. " pente2 moy = " .. (math.floor(avg(p2s) * 1000) / 1000))
    return print(mode .. " cb min/max = " .. (math.floor(math.min(unpack(cbs)) * 100) / 100) .. "/" .. (math.floor(math.max(unpack(cbs)) * 100) / 100))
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
