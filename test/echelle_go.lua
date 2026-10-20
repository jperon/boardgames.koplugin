local clock
clock = os.clock
local floor
floor = math.floor
package.loaded["datastorage"] = require("test.datastorage_stub")
os.execute("mkdir -p tests/tmp")
local format
format = string.format
local concat
concat = table.concat
local BgGo = require("bg_go")
local AiGo = require("ai_go")
local Score = require("bg_go_score")
local TAILLE = 9
local KOMI = AiGo.KOMI
local GRAINES = {
  20261016,
  20261017,
  20261018
}
local ITERATIONS = 400
local MAX_DEMI_COUP = 60
local moteur
moteur = function(graine)
  local position = AiGo.nouveau({
    taille = BgGo.taille,
    plateau = BgGo.plateau,
    joueur = BgGo.joueur,
    vues = BgGo.vues,
    komi = KOMI,
    graine = graine
  })
  local m = AiGo.moteur(position, 1, {
    iterations_max = ITERATIONS
  })
  local fini = false
  local coup = nil
  while not fini do
    fini, coup = m:avancer(1e9)
  end
  return coup
end
local marge_du_coup
marge_du_coup = function(coup, position)
  local aide = BgGo:exporter()
  if coup == 0 then
    BgGo:passer()
  else
    local x, y = position:vers_xy(coup)
    BgGo:placer(x, y)
  end
  local s = Score:score(BgGo.plateau, KOMI)
  BgGo:importer(aide)
  local m = s.noir - s.blanc
  return (position.joueur == 1) and m or -m
end
local partie
partie = function(graine)
  BgGo:commencer(TAILLE)
  local valeurs, n = { }, 0
  while n < MAX_DEMI_COUP do
    local position = AiGo.nouveau({
      taille = BgGo.taille,
      plateau = BgGo.plateau,
      joueur = BgGo.joueur,
      vues = BgGo.vues,
      komi = KOMI
    })
    local coup = moteur(graine + 100 * n)
    valeurs[#valeurs + 1] = math.abs(marge_du_coup(coup, position))
    if coup == 0 then
      BgGo:passer()
    else
      local x, y = position:vers_xy(coup)
      BgGo:placer(x, y)
    end
    n = n + 1
    if BgGo:deux_passes() then
      break
    end
  end
  return valeurs, n
end
local mediane
mediane = function(liste)
  local t
  do
    local _accum_0 = { }
    local _len_0 = 1
    for _index_0 = 1, #liste do
      local v = liste[_index_0]
      _accum_0[_len_0] = v
      _len_0 = _len_0 + 1
    end
    t = _accum_0
  end
  table.sort(t)
  local n = #t
  if n == 0 then
    return 0
  end
  if n % 2 == 1 then
    return t[floor((n + 1) / 2)]
  else
    return (t[floor(n / 2)] + t[floor(n / 2) + 1]) / 2
  end
end
local minimum
minimum = function(liste)
  local m = math.huge
  for _index_0 = 1, #liste do
    local v = liste[_index_0]
    m = math.min(m, v)
  end
  return m
end
local maximum
maximum = function(liste)
  local m = -math.huge
  for _index_0 = 1, #liste do
    local v = liste[_index_0]
    m = math.max(m, v)
  end
  return m
end
local moyenne
moyenne = function(liste)
  local t = 0
  for _index_0 = 1, #liste do
    local v = liste[_index_0]
    t = t + v
  end
  return t / #liste
end
local t0 = clock()
local toutes, total = { }, 0
for i, graine in ipairs(GRAINES) do
  local valeurs, n = partie(graine)
  total = total + n
  for _index_0 = 1, #valeurs do
    local v = valeurs[_index_0]
    toutes[#toutes + 1] = v
  end
  print("partie " .. tostring(i) .. " (graine " .. tostring(graine) .. ") : " .. tostring(n) .. " demi-coups, mediane |score| = " .. tostring(format('%6.2f', mediane(valeurs))))
end
print("")
print(tostring(GRAINES[1]) .. "/" .. tostring(GRAINES[2]) .. "/" .. tostring(GRAINES[3]) .. ", " .. tostring(ITERATIONS) .. " simulations par demi-coup, " .. tostring(total) .. " positions")
print("mediane de |score| (marge chinoise, points, point de vue du joueur au trait) : " .. tostring(format('%6.2f', mediane(toutes))))
print("moyenne : " .. tostring(format('%6.2f', moyenne(toutes))))
print("min / max : " .. tostring(format('%6.2f', minimum(toutes))) .. " / " .. tostring(format('%6.2f', maximum(toutes))))
return print("duree : " .. tostring(format('%.1f', clock() - t0)) .. " s")
