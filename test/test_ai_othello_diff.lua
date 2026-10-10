local helpers = require("test.helpers")
local Nouveau = require("ai_othello")
local Ref = require("test.ai_othello_ref")
local Othello = require("bg_othello")
local concat
concat = table.concat
local results = { }
local push
push = function(v)
  results[#results + 1] = v
end
local plateau_initial
plateau_initial = function()
  local ref = setmetatable({ }, {
    __index = Othello
  })
  ref:commencer()
  return ref.plateau, ref.joueur
end
local ensemble
ensemble = function(coups)
  local s = { }
  for _index_0 = 1, #coups do
    local c = coups[_index_0]
    s[c] = true
  end
  return s
end
local memes_coups
memes_coups = function(a, b, ctx)
  local sa, sb = ensemble(a), ensemble(b)
  local na, nb = 0, 0
  for _ in pairs(sa) do
    na = na + 1
  end
  for _ in pairs(sb) do
    nb = nb + 1
  end
  if na ~= nb then
    error(tostring(ctx) .. " : " .. tostring(na) .. " coups nouveau " .. tostring(concat((function()
      local _accum_0 = { }
      local _len_0 = 1
      for _index_0 = 1, #a do
        local c = a[_index_0]
        _accum_0[_len_0] = tostring(c)
        _len_0 = _len_0 + 1
      end
      return _accum_0
    end)(), ',')) .. " vs " .. tostring(nb) .. " oracle " .. tostring(concat((function()
      local _accum_0 = { }
      local _len_0 = 1
      for _index_0 = 1, #b do
        local c = b[_index_0]
        _accum_0[_len_0] = tostring(c)
        _len_0 = _len_0 + 1
      end
      return _accum_0
    end)(), ',')))
  end
  for c in pairs(sa) do
    if not sb[c] then
      error(tostring(ctx) .. " : coup " .. tostring(c) .. " seulement côté nouveau")
    end
  end
  return true
end
local memes_plateaux
memes_plateaux = function(a, b, ctx)
  for i = 1, 64 do
    if a.c[i] ~= b.c[i] then
      error(tostring(ctx) .. " : case " .. tostring(i) .. " = " .. tostring(a.c[i]) .. " (nouveau) vs " .. tostring(b.c[i]) .. " (oracle)")
    end
  end
  for p = 1, 2 do
    if a.n[p] ~= b.n[p] then
      error(tostring(ctx) .. " : compteur joueur " .. tostring(p) .. " = " .. tostring(a.n[p]) .. " (nouveau) vs " .. tostring(b.n[p]) .. " (oracle)")
    end
  end
  return true
end
push(helpers.runTest("othello différentiel 500 parties (nouveau bitboards vs oracle)", function()
  math.randomseed(20261011)
  for partie = 1, 500 do
    local pl, joueur = plateau_initial()
    local new = Nouveau.depuis_plateau(pl, joueur)
    local ref = Ref.depuis_plateau(pl, joueur)
    local plies = 0
    while true do
      plies = plies + 1
      if plies > 200 then
        error("partie " .. tostring(partie) .. " : plus de 200 plis")
      end
      local ctx = "partie " .. tostring(partie) .. " pli " .. tostring(plies)
      if new.trait ~= ref.trait then
        error(tostring(ctx) .. " : trait " .. tostring(new.trait) .. " vs " .. tostring(ref.trait))
      end
      memes_coups(new:coups(), ref:coups(), ctx)
      local sn, sr = new:evaluer(), ref:evaluer()
      if sn ~= sr then
        error(tostring(ctx) .. " : évaluation " .. tostring(sn) .. " vs " .. tostring(sr))
      end
      local coups = ref:coups()
      if #coups == 0 then
        memes_plateaux(new, ref, ctx)
        if new:fin() ~= ref:fin() then
          error(tostring(ctx) .. " : fin! " .. tostring(new:fin()) .. " vs " .. tostring(ref:fin()))
        end
        break
      end
      local c = coups[math.random(#coups)]
      local avant
      do
        local _accum_0 = { }
        local _len_0 = 1
        local _list_0 = new.c
        for _index_0 = 1, #_list_0 do
          local v = _list_0[_index_0]
          _accum_0[_len_0] = v
          _len_0 = _len_0 + 1
        end
        avant = _accum_0
      end
      local h1, h2 = new.h1, new.h2
      new:jouer(c)
      ref:jouer(c)
      memes_plateaux(new, ref, ctx)
      if new:fin() ~= ref:fin() then
        error(tostring(ctx) .. " : fin! après coup " .. tostring(c) .. " : " .. tostring(new:fin()) .. " vs " .. tostring(ref:fin()))
      end
      new:annuler()
      for i = 1, 64 do
        if new.c[i] ~= avant[i] then
          error(tostring(ctx) .. " : plateau non restauré après annulation du coup " .. tostring(c) .. " (case " .. tostring(i) .. ")")
        end
      end
      if new.h1 ~= h1 or new.h2 ~= h2 then
        error(tostring(ctx) .. " : hachage non restauré après annulation du coup " .. tostring(c))
      end
      new:jouer(c)
      memes_plateaux(new, ref, ctx)
    end
  end
  return true
end))
if not helpers.report(results) then
  os.exit(1)
end
return print("All tests passed")
