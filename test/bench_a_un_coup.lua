local Traversal = require("bg_traversal")
local floor
floor = math.floor
local sort
sort = table.sort
local ancien_a_un_coup
ancien_a_un_coup = function(self)
  local pp = self.p_plat
  for i = 1, 100 do
    local p = pp[i]
    if p and p.camp == self.trait then
      local x = (i - 1) % 10 + 1
      local y = floor((i - 1) / 10) + 1
      if #(self:coups_piece(x, y)) > 0 then
        return true
      end
    end
  end
  return false
end
local alea
alea = function(graine)
  local etat = graine
  return function(n)
    etat = (etat * 1103515245 + 12345) % 2147483648
    return etat % n + 1
  end
end
local jeu = Traversal.commencer({
  mode = "montagnes",
  graine = 20261124
})
local r = alea(99)
local coups_joues = 0
for i = 1, 25 do
  if jeu:fin() then
    break
  end
  local cs = jeu:coups()
  if #cs == 0 then
    break
  end
  jeu:jouer(cs[r(#cs)])
  coups_joues = coups_joues + 1
end
local ancien = ancien_a_un_coup(jeu)
local nouveau = jeu:a_un_coup()
print("position : mode=" .. tostring(jeu.mode) .. ", graine=" .. tostring(jeu.graine) .. ", " .. tostring(coups_joues) .. " plis, trait=" .. tostring(jeu:joueur()) .. ", " .. tostring(#jeu:calculer_coups()) .. " coups")
print("resultats : ancien=" .. tostring(ancien) .. ", nouveau=" .. tostring(nouveau))
local nb = 2000
for k = 1, 200 do
  ancien_a_un_coup(jeu)
  jeu:a_un_coup()
end
local temps_avant = { }
local temps_apres = { }
for tour = 1, 5 do
  local t0 = os.clock()
  for k = 1, nb do
    ancien_a_un_coup(jeu)
  end
  temps_avant[tour] = os.clock() - t0
  t0 = os.clock()
  for k = 1, nb do
    jeu:a_un_coup()
  end
  temps_apres[tour] = os.clock() - t0
end
sort(temps_avant)
sort(temps_apres)
local avant = temps_avant[3]
local apres = temps_apres[3]
print("avant (ancienne fonction) : " .. tostring(string.format("%.4f", avant)) .. " s pour " .. tostring(nb) .. " appels (medianne de 5 tours)")
print("apres (chemin rapide)     : " .. tostring(string.format("%.4f", apres)) .. " s pour " .. tostring(nb) .. " appels (medianne de 5 tours)")
return print("acceleration              : x" .. tostring(string.format("%.1f", avant / apres)))
