local clock
clock = os.clock
local floor
floor = math.floor
local getenv
getenv = os.getenv
local Nouveau = require("ai_othello")
local Oracle = require("test.ai_othello_ref")
local Othello = require("bg_othello")
local Recherche = require("bg_search")
local PROF = tonumber(getenv("BENCH_PROF")) or 5
local REPS = 5
local plateau_de
plateau_de = function(j)
  local _accum_0 = { }
  local _len_0 = 1
  for y = 1, 8 do
    do
      local _accum_1 = { }
      local _len_1 = 1
      for x = 1, 8 do
        _accum_1[_len_1] = j.c[(y - 1) * 8 + x]
        _len_1 = _len_1 + 1
      end
      _accum_0[_len_0] = _accum_1
    end
    _len_0 = _len_0 + 1
  end
  return _accum_0
end
local milieu
milieu = function(seed, plies)
  if plies == nil then
    plies = 40
  end
  local ref = setmetatable({ }, {
    __index = Othello
  })
  ref:commencer()
  math.randomseed(seed)
  local j = Oracle.depuis_plateau(ref.plateau, ref.joueur)
  for _ = 1, plies do
    local coups = j:coups()
    if #coups == 0 then
      break
    end
    j:jouer(coups[math.random(#coups)])
  end
  return {
    plateau = plateau_de(j),
    trait = j.trait
  }
end
local debit_coups
debit_coups = function(Ad, pos, n)
  if n == nil then
    n = 500
  end
  local jeu = Ad.depuis_plateau(pos.plateau, pos.trait)
  local t0 = clock()
  for _ = 1, n do
    jeu.ch1 = nil
    jeu:coups()
  end
  return n / ((clock() - t0) + 1e-9)
end
local mesure
mesure = function(Ad, pos)
  local best = nil
  for rep = 1, REPS do
    local jeu = Ad.depuis_plateau(pos.plateau, pos.trait)
    local coups = jeu:coups()
    local r = Recherche.nouveau(jeu, {
      profondeur = PROF,
      temps = 1e9,
      bruit = 0
    })
    collectgarbage("collect")
    local t0 = clock()
    local fini = false
    while not fini do
      fini = r:avancer(1e9)
    end
    local dt = clock() - t0
    if not best or dt < best.dt then
      best = { }
      best.nps = r.noeuds / (dt + 1e-9)
      best.noeuds = r.noeuds
      best.dt = dt
      best.coups = #coups
      best.prof = r.profondeur_atteinte
    end
  end
  best.dc = debit_coups(Ad, pos)
  return best
end
local seeds = {
  101,
  202,
  303,
  404,
  505,
  606
}
local positions
do
  local _accum_0 = { }
  local _len_0 = 1
  for _index_0 = 1, #seeds do
    local s = seeds[_index_0]
    _accum_0[_len_0] = milieu(s)
    _len_0 = _len_0 + 1
  end
  positions = _accum_0
end
local _list_0 = {
  Oracle,
  Nouveau
}
for _index_0 = 1, #_list_0 do
  local Ad = _list_0[_index_0]
  local jeu = Ad.depuis_plateau(positions[1].plateau, positions[1].trait)
  local r = Recherche.nouveau(jeu, {
    profondeur = 3,
    temps = 1e9,
    bruit = 0
  })
  local fini = false
  while not fini do
    fini = r:avancer(1e9)
  end
end
print("jeu\tcoups\toracle_nps\tnouveau_nps\tratio\toracle_noeuds\tnouveau_noeuds")
local sn, so, nc, oc = 0, 0, 0, 0
for i, pos in ipairs(positions) do
  local o = mesure(Oracle, pos)
  local n = mesure(Nouveau, pos)
  sn = sn + n.nps
  so = so + o.nps
  nc = nc + n.noeuds
  oc = oc + o.noeuds
  print(tostring(i) .. "\t" .. tostring(n.coups) .. "\t" .. tostring(floor(o.nps)) .. "\t" .. tostring(floor(n.nps)) .. "\t" .. tostring(floor(n.nps / (o.nps + 1e-9) * 100) / 100) .. "\t" .. tostring(o.noeuds) .. "\t" .. tostring(n.noeuds))
end
print("total\t\t" .. tostring(floor(so / #positions)) .. "\t" .. tostring(floor(sn / #positions)) .. "\t" .. tostring(floor(sn / (so + 1e-9) * 100) / 100))
print("coups/s oracle " .. tostring(floor(debit_coups(Oracle, positions[1]))) .. "  nouveau " .. tostring(floor(debit_coups(Nouveau, positions[1]))))
return print("profondeur " .. tostring(PROF) .. ", nœuds cumulés oracle " .. tostring(oc) .. ", nouveau " .. tostring(nc))
