require("test.helpers")
local Go = require("bg_go")
local verifier_copie
verifier_copie = function(x, y)
  if not (Go:dans_plateau(x, y)) then
    return nil, "hors plateau"
  end
  if Go.plateau[y][x] ~= 0 then
    return nil, "occupée"
  end
  local sauvegarde = Go.plateau
  Go.plateau = Go:copier()
  Go.plateau[y][x] = Go.joueur
  Go:retirer(x, y)
  local _, lib = Go:groupe(x, y)
  if #lib == 0 then
    Go.plateau = sauvegarde
    return nil, "suicide"
  end
  local deja = Go.vues[Go:cle()]
  Go.plateau = sauvegarde
  if deja then
    return nil, "ko"
  end
  return true
end
local verifier_en_place
verifier_en_place = function(x, y)
  return Go:verifier_coup(x, y)
end
math.randomseed(20261124)
Go:commencer(19)
local coups = 0
while coups < 120 do
  local x = math.random(1, 19)
  local y = math.random(1, 19)
  if Go:verifier_coup(x, y) then
    Go:placer(x, y)
    coups = coups + 1
  end
end
local vides = { }
for y = 1, 19 do
  for x = 1, 19 do
    if Go.plateau[y][x] == 0 then
      vides[#vides + 1] = {
        x,
        y
      }
    end
  end
end
local mesurer
mesurer = function(verifier)
  local debut = os.clock()
  for _ = 1, 50 do
    for _index_0 = 1, #vides do
      local _des_0 = vides[_index_0]
      local x, y
      x, y = _des_0[1], _des_0[2]
      verifier(x, y)
    end
  end
  return os.clock() - debut
end
mesurer(verifier_copie)
mesurer(verifier_en_place)
local temps_copie, temps_place = { }, { }
for essai = 1, 7 do
  if essai % 2 == 1 then
    temps_copie[#temps_copie + 1] = mesurer(verifier_copie)
    temps_place[#temps_place + 1] = mesurer(verifier_en_place)
  else
    temps_place[#temps_place + 1] = mesurer(verifier_en_place)
    temps_copie[#temps_copie + 1] = mesurer(verifier_copie)
  end
end
table.sort(temps_copie)
table.sort(temps_place)
local avant = temps_copie[4]
local apres = temps_place[4]
print("Position 19x19 : " .. tostring(coups) .. " pierres, " .. tostring(#vides) .. " intersections vides")
print("50 passes de l'aide, ancienne version (copie) : " .. tostring(string.format("%.3f", avant)) .. " s (mediane de 7)")
print("50 passes de l'aide, version en place          : " .. tostring(string.format("%.3f", apres)) .. " s (mediane de 7)")
return print("Acceleration : " .. tostring(string.format("%.2f", avant / apres)) .. " x")
