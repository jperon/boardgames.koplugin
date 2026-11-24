local clock
clock = os.clock
local concat
concat = table.concat
local Latrunculorum = require("ai_latrunculorum")
local Recherche = require("bg_search")
local idx
idx = function(x, y)
  return (y - 1) * 8 + x
end
local cle_coup
cle_coup = function(c)
  if not (c) then
    return "nil"
  end
  if c.type == "placement" or c.type == "retrait" then
    return tostring(c.type) .. " " .. tostring(c.x) .. "," .. tostring(c.y)
  end
  local parts = {
    tostring(c.depart[1]) .. "," .. tostring(c.depart[2])
  }
  local _list_0 = c.chemin
  for _index_0 = 1, #_list_0 do
    local s = _list_0[_index_0]
    parts[#parts + 1] = tostring(s[1]) .. "," .. tostring(s[2])
  end
  return concat(parts, ">")
end
local position_aleatoire
position_aleatoire = function(graine, apres_pose)
  math.randomseed(graine)
  local j = Latrunculorum.nouveau()
  local joues = 0
  while j:fin() == nil and joues < 40 do
    local coups = j:coups()
    if #coups == 0 then
      break
    end
    j:jouer(coups[math.random(#coups)])
    joues = joues + 1
  end
  for n = 1, apres_pose do
    if j:fin() ~= nil then
      break
    end
    local coups = j:coups()
    if #coups == 0 then
      break
    end
    j:jouer(coups[math.random(#coups)])
  end
  return j
end
local PROFONDEUR = 3
local GRAINES = {
  20261124,
  20261125,
  20261126,
  20261127,
  20261128
}
print("Latrunculorum — recherche à profondeur " .. tostring(PROFONDEUR) .. ", 5 positions")
local temps_total, noeuds_total = 0, 0
for k = 1, #GRAINES do
  local graine = GRAINES[k]
  local j = position_aleatoire(graine, 12)
  local r = Recherche.nouveau(j, {
    profondeur = PROFONDEUR,
    temps = 1e12,
    bruit = 0,
    horloge = function()
      return clock() * 1000
    end
  })
  local debut = clock()
  while true do
    local fini = r:avancer(1e9)
    if fini then
      break
    end
  end
  local duree = clock() - debut
  temps_total = temps_total + duree
  noeuds_total = noeuds_total + r.noeuds
  print("  position " .. tostring(k) .. " (graine " .. tostring(graine) .. ") : " .. tostring(("%.3f"):format(duree)) .. " s, " .. tostring(r.noeuds) .. " noeuds, " .. tostring(("%.0f"):format(r.noeuds / duree)) .. " noeuds/s, meilleur " .. tostring(cle_coup(r.meilleur)) .. ", score " .. tostring(r.score) .. ", profondeur " .. tostring(r.profondeur_atteinte))
end
return print("TOTAL : " .. tostring(("%.3f"):format(temps_total)) .. " s, " .. tostring(noeuds_total) .. " noeuds, " .. tostring(("%.0f"):format(noeuds_total / temps_total)) .. " noeuds/s")
