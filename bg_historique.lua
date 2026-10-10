local Historique = { }
Historique.__index = Historique
Historique.BORNE = 300
Historique.nouveau = function(borne)
  return setmetatable({
    borne = borne or Historique.BORNE,
    t = { }
  }, Historique)
end
Historique.pousser = function(self, instantane)
  self.t[#self.t + 1] = instantane
  while #self.t > self.borne do
    table.remove(self.t, 1)
  end
  return instantane
end
Historique.annuler = function(self)
  local n = #self.t
  if n == 0 then
    return nil
  end
  return table.remove(self.t, n)
end
Historique.peut_annuler = function(self)
  return #self.t > 0
end
Historique.vider = function(self)
  self.t = { }
  return true
end
Historique.taille = function(self)
  return #self.t
end
return {
  Historique = Historique
}
