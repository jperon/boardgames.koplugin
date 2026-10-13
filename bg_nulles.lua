local Nulles = { }
Nulles.materiel_insuffisant = function(pieces)
  if not (pieces) then
    return false
  end
  local cavaliers = 0
  local fous = 0
  local couleur_fou = nil
  for _index_0 = 1, #pieces do
    local p = pieces[_index_0]
    local t = p.type
    if t == "P" or t == "R" or t == "Q" then
      return false
    elseif t == "N" then
      cavaliers = cavaliers + 1
    elseif t == "B" then
      fous = fous + 1
      if couleur_fou == nil then
        couleur_fou = p.case_couleur
      elseif couleur_fou ~= p.case_couleur then
        return false
      end
    end
  end
  if fous > 0 then
    return cavaliers == 0
  else
    return cavaliers <= 1
  end
end
local Suivi = { }
Suivi.__index = Suivi
Suivi.ajouter = function(self, cle, remet_a_zero)
  if remet_a_zero then
    self.cles = { }
    self.compteur = 0
  elseif #self.cles > 0 then
    self.compteur = self.compteur + 1
  end
  self.cles[#self.cles + 1] = cle
  return cle
end
Suivi.nb_repetitions = function(self)
  local n = #self.cles
  if n == 0 then
    return 0
  end
  local derniere = self.cles[n]
  local compte = 0
  local _list_0 = self.cles
  for _index_0 = 1, #_list_0 do
    local c = _list_0[_index_0]
    if c == derniere then
      compte = compte + 1
    end
  end
  return compte
end
Suivi.demi_coups_sans_prise = function(self)
  return self.compteur
end
Suivi.triple_repetition = function(self)
  return self:nb_repetitions() >= 3
end
Suivi.cinquante_coups = function(self)
  return self.compteur >= 100
end
Nulles.nouveau_suivi = function()
  return setmetatable({
    cles = { },
    compteur = 0
  }, Suivi)
end
return {
  Nulles = Nulles
}
