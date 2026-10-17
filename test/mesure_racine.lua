-- Banc A/B de l'élagage à la racine (analyse de parties).
-- A = Recherche.scores_racine (référence : fenêtre pleine pour chaque coup).
-- B = Recherche.scores_racine avec opts.elaguer = true (à implémenter) :
--     seuls le meilleur et le deuxième meilleur doivent être EXACTS.
-- Usage : LUA_PATH='./?.lua;;' luajit test/mesure_racine.lua <taille> <positions> <profondeur>
local Nouveau = require "ai_checkers"
local Rech = require "bg_search"
local taille = tonumber(arg[1]) or 10
local N = tonumber(arg[2]) or 40
local prof = tonumber(arg[3]) or 4
math.randomseed(42)
local j = Nouveau.nouveau{taille = taille}
local joues = {}
for p = 1, N do
  local l = j:coups(); if #l == 0 then break end
  local c = l[math.random(#l)]
  joues[#joues+1] = c
  j:jouer(c)
end
-- Deux meilleurs scores d'une liste, tri décroissant STABLE (comme EvalSearch).
local function top2(s)
  local t = {}
  for i, x in ipairs(s) do t[i] = {score = x.score, i = i, coup = x.coup} end
  table.sort(t, function(a, b) if a.score ~= b.score then return a.score > b.score end return a.i < b.i end)
  return t[1], t[2]
end
local function run(elaguer)
  local jj = Nouveau.nouveau{taille = taille}
  local res = {}
  collectgarbage()
  local t0 = os.clock()
  for p = 0, #joues do
    local s = Rech.scores_racine(jj, {profondeur = prof, temps = 1e9, elaguer = elaguer})
    local a, b = top2(s)
    res[#res+1] = {a and a.score, b and b.score, a and a.i, #s}
    if joues[p+1] then jj:jouer(joues[p+1]) end
  end
  return os.clock() - t0, res
end
local ta, ra = run(false)
local tb, rb = run(true)
local ecarts = 0
for i = 1, #ra do
  for k = 1, 4 do if ra[i][k] ~= rb[i][k] then ecarts = ecarts + 1; print(("ECART position %d champ %d : A=%s B=%s"):format(i, k, tostring(ra[i][k]), tostring(rb[i][k]))) break end end
end
print(string.format("taille=%d prof=%d positions=%d  A=%.2fs  B=%.2fs  gain=%.2fx  positions_avec_ecart(meilleur,second,indice,nb_coups)=%d", taille, prof, #ra, ta, tb, ta / tb, ecarts))
