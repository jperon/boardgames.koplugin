local NullesDames = { }
NullesDames.COUPS_SANS_PION_NI_PRISE = 25
NullesDames.COUPS_FINALE_DAMES = 16
NullesDames.finale_de_dames = function(materiel)
  local b = materiel.blancs
  local n = materiel.noirs
  local total
  total = function(c)
    return c.dames * 100 + c.pions
  end
  if b.dames == 1 and n.dames == 1 and b.pions == 0 and n.pions == 0 then
    return "immediate"
  end
  if total(b) == 200 and total(n) == 100 then
    return "immediate"
  end
  if total(b) == 100 and total(n) == 200 then
    return "immediate"
  end
  if total(n) == 100 then
    if total(b) == 300 or total(b) == 201 or total(b) == 102 then
      return "compte"
    end
  end
  if total(b) == 100 then
    if total(n) == 300 or total(n) == 201 or total(n) == 102 then
      return "compte"
    end
  end
  return nil
end
NullesDames.materiel = function(codes, taille)
  local blancs = {
    dames = 0,
    pions = 0
  }
  local noirs = {
    dames = 0,
    pions = 0
  }
  for y = 1, taille do
    local row = codes[y]
    if row then
      for x = 1, taille do
        local code = row[x]
        if code == 1 then
          blancs.pions = blancs.pions + 1
        elseif code == 2 then
          noirs.pions = noirs.pions + 1
        elseif code == 3 then
          blancs.dames = blancs.dames + 1
        elseif code == 4 then
          noirs.dames = noirs.dames + 1
        end
      end
    end
  end
  return {
    blancs = blancs,
    noirs = noirs
  }
end
local Suivi = { }
Suivi.__index = Suivi
Suivi.ajouter = function(self, cle, remet_a_zero, finale)
  if remet_a_zero then
    self.cles = { }
    self.compteur = 0
  else
    self.compteur = self.compteur + 1
  end
  self.cles[#self.cles + 1] = cle
  if finale == "immediate" then
    self.finale = "immediate"
    self.coups_finale = 0
  elseif finale == "compte" then
    if self.finale ~= "compte" then
      self.finale = "compte"
      self.coups_finale = 0
    end
    self.coups_finale = self.coups_finale + 1
  else
    self.finale = nil
    self.coups_finale = 0
  end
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
Suivi.demi_coups_finale = function(self)
  return self.coups_finale or 0
end
Suivi.triple_repetition = function(self)
  return self:nb_repetitions() >= 3
end
Suivi.regle_des_25_coups = function(self)
  return self.compteur >= NullesDames.COUPS_SANS_PION_NI_PRISE
end
Suivi.nulle_finale = function(self)
  if self.finale == "immediate" then
    return true
  end
  if self.finale == "compte" and self.coups_finale >= 2 * NullesDames.COUPS_FINALE_DAMES then
    return true
  end
  return false
end
Suivi.raison = function(self)
  if self:triple_repetition() then
    return "triple"
  end
  if self:regle_des_25_coups() then
    return "25coups"
  end
  if self:nulle_finale() then
    return "finale"
  end
  return nil
end
NullesDames.nouveau_suivi = function()
  return setmetatable({
    cles = { },
    compteur = 0,
    finale = nil,
    coups_finale = 0
  }, Suivi)
end
return {
  NullesDames = NullesDames
}
