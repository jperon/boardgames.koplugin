local helpers = require("test.helpers")
local Nouveau = require("ai_checkers")
local Ref = require("test.ai_checkers_ref")
local concat, sort
do
  local _obj_0 = table
  concat, sort = _obj_0.concat, _obj_0.sort
end
local MAT = 1000000
local results = { }
local push
push = function(v)
  results[#results + 1] = v
end
local canon
canon = function(coup)
  local parts = { }
  parts[1] = tostring(coup.depart[1]) .. "," .. tostring(coup.depart[2])
  local _list_0 = coup.chemin
  for _index_0 = 1, #_list_0 do
    local p = _list_0[_index_0]
    parts[#parts + 1] = "[" .. tostring(p[1]) .. "," .. tostring(p[2]) .. "]"
  end
  local s = concat(parts, ">")
  if #coup.prises > 0 then
    local ps = { }
    local _list_1 = coup.prises
    for _index_0 = 1, #_list_1 do
      local q = _list_1[_index_0]
      ps[#ps + 1] = "x" .. tostring(q[1]) .. "," .. tostring(q[2])
    end
    s = s .. ("/" .. concat(ps, ","))
  end
  return s
end
local ensemble
ensemble = function(coups)
  local t
  do
    local _accum_0 = { }
    local _len_0 = 1
    for _index_0 = 1, #coups do
      local c = coups[_index_0]
      _accum_0[_len_0] = canon(c)
      _len_0 = _len_0 + 1
    end
    t = _accum_0
  end
  sort(t)
  return concat(t, "|")
end
local partie
partie = function(n, graine, max_tours)
  math.randomseed(graine)
  local j = Nouveau.nouveau({
    taille = n
  })
  local r = Ref.nouveau({
    taille = n
  })
  local tour = 0
  local tag = ""
  while tour < max_tours do
    tour = tour + 1
    tag = "taille " .. tostring(n) .. " graine " .. tostring(graine) .. " tour " .. tostring(tour)
    local cj = j:coups()
    local cr = r:coups()
    helpers.assertEqual(ensemble(cj), ensemble(cr), "coups " .. tostring(tag))
    helpers.assertEqual(j:fin(), r:fin(), "fin " .. tostring(tag))
    helpers.assertEqual((j:fin() == nil), (#cj > 0), "fin/coherence " .. tostring(tag))
    helpers.assertEqual(j:evaluer(), r:evaluer(), "eval " .. tostring(tag))
    helpers.assertEqual(ensemble(j:coups_tactiques()), ensemble(r:coups_tactiques()), "tactiques " .. tostring(tag))
    helpers.assertEqual(j:mobilite(1), r:mobilite(1), "mobilite blanche " .. tostring(tag))
    helpers.assertEqual(j:mobilite(2), r:mobilite(2), "mobilite noire " .. tostring(tag))
    local h1j, h2j = j:hachage()
    local h1r, h2r = r:hachage()
    helpers.assertEqual(h1j, h1r, "h1 " .. tostring(tag))
    helpers.assertEqual(h2j, h2r, "h2 " .. tostring(tag))
    if #cj == 0 then
      break
    end
    local avant
    do
      local _accum_0 = { }
      local _len_0 = 1
      local _list_0 = j.c
      for _index_0 = 1, #_list_0 do
        local v = _list_0[_index_0]
        _accum_0[_len_0] = v
        _len_0 = _len_0 + 1
      end
      avant = _accum_0
    end
    local at, ah1, ah2 = j.trait, h1j, h2j
    local coup = cj[math.random(#cj)]
    j:jouer(coup)
    j:annuler()
    helpers.assertEqual(j.trait, at, "aller-retour trait " .. tostring(tag))
    helpers.assertEqual(j.h1, ah1, "aller-retour h1 " .. tostring(tag))
    helpers.assertEqual(j.h2, ah2, "aller-retour h2 " .. tostring(tag))
    for i = 1, n * n do
      helpers.assertEqual(j.c[i], avant[i], "aller-retour case " .. tostring(i) .. " " .. tostring(tag))
    end
    local cs = canon(coup)
    local em = nil
    for _index_0 = 1, #cr do
      local m = cr[_index_0]
      if canon(m) == cs then
        em = m
      end
    end
    helpers.assertTrue(em ~= nil, "coup ref introuvable " .. tostring(cs))
    j:jouer(coup)
    r:jouer(em)
    for i = 1, n * n do
      helpers.assertEqual(j.c[i], r.c[i], "apres coup case " .. tostring(i) .. " " .. tostring(tag))
    end
    helpers.assertEqual(j.trait, r.trait, "trait " .. tostring(tag))
    local hj1, hj2 = j:hachage()
    local hr1, hr2 = r:hachage()
    helpers.assertEqual(hj1, hr1, "h1 apres " .. tostring(tag))
    helpers.assertEqual(hj2, hr2, "h2 apres " .. tostring(tag))
  end
  if #(j:coups()) == 0 then
    helpers.assertEqual(j:fin(), -MAT, "fin de partie " .. tostring(tag))
    helpers.assertEqual(r:fin(), -MAT, "fin de partie ref " .. tostring(tag))
  end
  return tour
end
push(helpers.runTest("différentiel oracle : 500 parties (250 8x8 + 250 10x10, graines fixes)", function()
  local total = 0
  for g = 1, 250 do
    total = total + partie(8, 510000 + g, 300)
  end
  for g = 1, 250 do
    total = total + partie(10, 610000 + g, 300)
  end
  return print("\n  " .. tostring(total) .. " tours verifies")
end))
if not helpers.report(results) then
  os.exit(1)
end
return print("All tests passed")
