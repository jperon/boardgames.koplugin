local clock, getenv
do
  local _obj_0 = os
  clock, getenv = _obj_0.clock, _obj_0.getenv
end
local format
format = string.format
local concat
concat = table.concat
local Nouveau = require("ai_checkers")
local Ref = require("test.ai_checkers_ref")
local Recherche = require("bg_search")
local PROF = (tonumber(getenv("BENCH_PROF"))) or 8
local POSITIONS = {
  {
    1,
    12
  },
  {
    3,
    16
  },
  {
    7,
    12
  },
  {
    9,
    12
  },
  {
    13,
    14
  },
  {
    15,
    16
  }
}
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
local position
position = function(seed, plies)
  math.randomseed(seed)
  local r = Ref.nouveau({
    taille = 8
  })
  local j = Nouveau.nouveau({
    taille = 8
  })
  for p = 1, plies do
    local cr = r:coups()
    if #cr == 0 then
      break
    end
    local coup = cr[math.random(#cr)]
    local cs = canon(coup)
    local em = nil
    local _list_0 = j:coups()
    for _index_0 = 1, #_list_0 do
      local m = _list_0[_index_0]
      if canon(m) == cs then
        em = m
      end
    end
    if not (em) then
      error("coup ref introuvable " .. tostring(cs))
    end
    r:jouer(coup)
    j:jouer(em)
  end
  for i = 1, 64 do
    if j.c[i] ~= r.c[i] then
      error("position " .. tostring(seed) .. " : case " .. tostring(i) .. " divergente")
    end
  end
  if j:evaluer() ~= r:evaluer() then
    error("position " .. tostring(seed) .. " : eval divergente " .. tostring(j:evaluer()) .. " vs " .. tostring(r:evaluer()))
  end
  if j.h1 ~= r.h1 or j.h2 ~= r.h2 then
    error("position " .. tostring(seed) .. " : hash divergent")
  end
  return {
    nouveau = j,
    ref = r
  }
end
local mesure
mesure = function(jeu)
  local meilleur = nil
  for essai = 1, 3 do
    collectgarbage("collect")
    local r = Recherche.nouveau(jeu, {
      profondeur = PROF,
      temps = 1e9
    })
    local t0 = clock()
    while true do
      local fini = r:avancer(1e9)
      if fini then
        break
      end
    end
    local dt = clock() - t0
    local m = {
      nps = r.noeuds / (dt + 1e-9),
      noeuds = r.noeuds,
      dt = dt,
      prof = r.profondeur_atteinte
    }
    if not meilleur or m.nps > meilleur.nps then
      meilleur = m
    end
  end
  return meilleur
end
local echauffer
echauffer = function(jeu)
  local r = Recherche.nouveau(jeu, {
    profondeur = 4,
    temps = 1e9
  })
  while true do
    local fini = r:avancer(1e9)
    if fini then
      break
    end
  end
  return nil
end
local debit_coups
debit_coups = function(jeu, n)
  if n == nil then
    n = 20000
  end
  local coups = jeu:coups()
  local mv = coups[1]
  collectgarbage("collect")
  local t0 = clock()
  for i = 1, n do
    jeu:jouer(mv)
    jeu:coups()
    jeu:annuler()
  end
  return n / (clock() - t0 + 1e-9)
end
local debit_eval
debit_eval = function(jeu, n)
  if n == nil then
    n = 100000
  end
  collectgarbage("collect")
  local t0 = clock()
  for i = 1, n do
    jeu:evaluer()
  end
  return n / (clock() - t0 + 1e-9)
end
local debit_jouer
debit_jouer = function(jeu, n)
  if n == nil then
    n = 200000
  end
  local coups = jeu:coups()
  local mv = coups[math.random(#coups)]
  collectgarbage("collect")
  local t0 = clock()
  for i = 1, n do
    jeu:jouer(mv)
    jeu:annuler()
  end
  return n / (clock() - t0 + 1e-9)
end
local positions
do
  local _accum_0 = { }
  local _len_0 = 1
  for _index_0 = 1, #POSITIONS do
    local spec = POSITIONS[_index_0]
    _accum_0[_len_0] = position(spec[1], spec[2])
    _len_0 = _len_0 + 1
  end
  positions = _accum_0
end
echauffer(positions[1].ref)
echauffer(positions[1].nouveau)
print(format("profondeur\t%d", PROF))
print("position\tgraine\tplies\tcoups\tdep\toracle_nps\tnouveau_nps\tratio")
local tot_o, tot_n, tot_no, tot_nn = 0, 0, 0, 0
for i, p in ipairs(positions) do
  local m_r = mesure(p.ref)
  local m_n = mesure(p.nouveau)
  local nc = #(p.nouveau:coups())
  tot_o = tot_o + m_r.dt
  tot_n = tot_n + m_n.dt
  tot_no = tot_no + m_r.noeuds
  tot_nn = tot_nn + m_n.noeuds
  print(format("milieu%d\t%d\t%d\t%d\t%d\t%.0f\t%.0f\t%.2fx", i, POSITIONS[i][1], POSITIONS[i][2], nc, m_r.prof, m_r.nps, m_n.nps, m_n.nps / m_r.nps))
end
print(format("TOTAL\t\t\t\t\t%.0f\t%.0f\t%.2fx", tot_no / (tot_o + 1e-9), tot_nn / (tot_n + 1e-9), (tot_nn / (tot_n + 1e-9)) / (tot_no / (tot_o + 1e-9))))
local p1 = positions[1].nouveau
local r1 = positions[1].ref
print("\nmicro (position 1) : coups/s (pattern recherche), eval/s, jouer+annuler/s")
print(format("ancien (oracle)\t%.0f\t%.0f\t%.0f", debit_coups(r1), debit_eval(r1), debit_jouer(r1)))
print(format("bitboards\t%.0f\t%.0f\t%.0f", debit_coups(p1), debit_eval(p1), debit_jouer(p1)))
return print("\nevaluation identique sur les 6 positions (tolerance zero) : OK")
