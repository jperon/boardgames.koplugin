require("test.helpers")
local faux = require("test.faux_koreader")
package.loaded["ui/widget/overlapgroup"] = faux.widget()
package.loaded["ui/widget/iconwidget"] = faux.widget()
package.loaded["ui/geometry"] = {
  new = function(_, o)
    return o or { }
  end
}
package.loaded["ui/gesturerange"] = {
  new = function(_, o)
    return o or { }
  end
}
package.loaded["ui/widget/textboxwidget"].setText = function() end
package.loaded["ffi/blitbuffer"] = {
  COLOR_WHITE = 0,
  COLOR_BLACK = 1,
  COLOR_GRAY_E = 2
}
local Rithmo = require("board_games_rithmomachia")
local Moteur = require("ai_rithmomachia")
local V = require("victoires_ui")
local S = Rithmo.S
local def = Rithmo.def
local floor, random
do
  local _obj_0 = math
  floor, random = _obj_0.floor, _obj_0.random
end
local partie_neuve
partie_neuve = function()
  S.victoires = {
    bonis = {
      seuil = 1000000
    }
  }
  S.nul_apres = 10000
  S.jeu = Moteur.nouveau({
    victoires = S.victoires,
    nul_apres = S.nul_apres
  })
  S.journal = { }
  S.coups_joues = 0
  S.sauvegarde_finie = false
end
local rejouer_avant
rejouer_avant = function(liste)
  local v = S.victoires or V.defaut()
  S.jeu = Moteur.nouveau({
    victoires = v,
    nul_apres = S.nul_apres or 100
  })
  S.victoires = v
  S.journal = { }
  S.coups_joues = 0
  S.sauvegarde_finie = false
  S.jeu.sans_verification = false
  local _list_0 = (liste or { })
  for _index_0 = 1, #_list_0 do
    local codage = _list_0[_index_0]
    local trouve = nil
    local _list_1 = S.jeu:coups_complets()
    for _index_1 = 1, #_list_1 do
      local c = _list_1[_index_1]
      if (Moteur.codage_coup(c)) == codage then
        trouve = c
        break
      end
    end
    if not trouve and codage:find(">", 1, true) then
      local c = Moteur.decodage_coup(codage)
      if c and S.jeu:coup_legal(c) then
        trouve = c
      end
    end
    if not (trouve) then
      return false
    end
    S.jeu:jouer(trouve)
    S.journal[#S.journal + 1] = codage
    S.coups_joues = S.coups_joues + 1
  end
  return true
end
partie_neuve()
random(20261124)
local prises = 0
for tour = 1, 200 do
  if #S.journal >= 65 and prises >= 5 then
    break
  end
  local l = S.jeu:coups_complets()
  if #l == 0 or S.jeu:vainqueur() ~= nil then
    break
  end
  local avec_prise
  do
    local _accum_0 = { }
    local _len_0 = 1
    for _index_0 = 1, #l do
      local c = l[_index_0]
      if #c.victimes > 0 or #c.victimes_avant > 0 then
        _accum_0[_len_0] = c
        _len_0 = _len_0 + 1
      end
    end
    avec_prise = _accum_0
  end
  local c
  if #avec_prise > 0 then
    c = avec_prise[floor(random() * #avec_prise) + 1]
  else
    c = l[floor(random() * #l) + 1]
  end
  if #c.victimes > 0 or #c.victimes_avant > 0 then
    prises = prises + 1
  end
  def.appliquer_coup_machine(c, nil)
end
local journal
do
  local _accum_0 = { }
  local _len_0 = 1
  local _list_0 = S.journal
  for _index_0 = 1, #_list_0 do
    local k = _list_0[_index_0]
    _accum_0[_len_0] = k
    _len_0 = _len_0 + 1
  end
  journal = _accum_0
end
local attendu = S.jeu:exporter()
local devant
do
  local _accum_0 = { }
  local _len_0 = 1
  for _index_0 = 1, #journal do
    local k = journal[_index_0]
    if k:find(">", 1, true) then
      _accum_0[_len_0] = k
      _len_0 = _len_0 + 1
    end
  end
  devant = _accum_0
end
local mesurer
mesurer = function(fonction)
  local debut = os.clock()
  for _ = 1, 3 do
    if not (fonction(journal)) then
      error("rejouer a refuse la partie")
    end
    if not (S.jeu:exporter() == attendu) then
      error("position differente apres rejouer")
    end
  end
  return (os.clock() - debut) / 3
end
rejouer_avant(journal)
local temps_avant = { }
local temps_apres = { }
for essai = 1, 3 do
  if essai % 2 == 1 then
    temps_avant[#temps_avant + 1] = mesurer(rejouer_avant)
    temps_apres[#temps_apres + 1] = mesurer(def.rejouer)
  else
    temps_apres[#temps_apres + 1] = mesurer(def.rejouer)
    temps_avant[#temps_avant + 1] = mesurer(rejouer_avant)
  end
end
table.sort(temps_avant)
table.sort(temps_apres)
local avant = temps_avant[2]
local apres = temps_apres[2]
print("Partie de " .. tostring(#journal) .. " coups, " .. tostring(prises) .. " prises, " .. tostring(#devant) .. " captures AVANT (relais)")
print("Ancien rejouer (enumeration) : " .. tostring(string.format("%.3f", avant)) .. " s (mediane de 3)")
print("Nouveau rejouer (decodage)   : " .. tostring(string.format("%.3f", apres)) .. " s (mediane de 3)")
return print("Acceleration : " .. tostring(string.format("%.1f", avant / apres)) .. " x")
