local clock
clock = os.clock
local floor
floor = math.floor
local Ai = require("ai_rithmomachia")
local Recherche = require("bg_search")
local initial
initial = function()
  local ai = Ai.nouveau()
  ai.victoires = { }
  return ai
end
local milieu
milieu = function(seed, plies)
  if plies == nil then
    plies = 12
  end
  math.randomseed(seed)
  local ai = Ai.nouveau()
  ai.victoires = { }
  for p = 1, plies do
    if ai:fin() then
      break
    end
    local coups = ai:coups()
    if #coups == 0 then
      break
    end
    ai:jouer(coups[math.random(#coups)])
  end
  return ai
end
local debit_coups
debit_coups = function(ai, n)
  if n == nil then
    n = 300
  end
  local t0 = clock()
  for i = 1, n do
    ai._ccoups = nil
    ai:coups()
  end
  local dt = clock() - t0
  return n / (dt + 1e-9)
end
local mesure
mesure = function(nom, ai)
  local coups = ai:coups()
  local dc = debit_coups(ai)
  local r = Recherche.nouveau(ai, {
    niveau = 5
  })
  local t0 = clock()
  local fini = false
  while not fini do
    fini = r:avancer(1e9)
  end
  local dt = clock() - t0
  local nps = r.noeuds / (dt + 1e-9)
  return print(tostring(nom) .. "\tcoups_legaux=" .. tostring(#coups) .. "\tcoups/s=" .. tostring(floor(dc)) .. "\ttemps5=" .. tostring(floor(dt * 1000)) .. "ms\tnps=" .. tostring(floor(nps)) .. "\tnoeuds=" .. tostring(r.noeuds) .. "\tprof=" .. tostring(r.profondeur_atteinte))
end
print("position\tcoups_legaux\tcoups/s\ttemps5\tnps\tnoeuds\tprof")
mesure("initiale", initial())
mesure("milieu1", milieu(101))
mesure("milieu2", milieu(202))
return mesure("milieu3", milieu(303))
