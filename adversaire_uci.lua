local Uci = require("bg_uci")
local defaut_uimanager
defaut_uimanager = function()
  local ok, u = pcall(require, "ui/uimanager")
  return ok and u or nil
end
local AdversaireUci = { }
AdversaireUci.nouveau = function(opts)
  if opts == nil then
    opts = { }
  end
  local a = {
    niveau = opts.niveau or 5,
    chemin = opts.chemin or Uci.localiser_binaire(),
    uimanager = opts.uimanager or defaut_uimanager(),
    intervalle = opts.intervalle or 0.05,
    max_sondages = opts.max_sondages or 400,
    uci = opts.uci,
    transport = opts.transport,
    prete = false,
    annule = false,
    tache = nil,
    rappel = nil,
    sondages = 0
  }
  setmetatable(a, {
    __index = AdversaireUci.methodes
  })
  return a
end
AdversaireUci.methodes = {
  demarrer = function(self)
    if self.prete then
      return true
    end
    if self.uci then
      self.prete = true
      return true
    end
    local transport = self.transport
    if not (transport) then
      if not (self.chemin) then
        return nil, "aucun binaire Stockfish trouvé"
      end
      local err
      transport, err = Uci.transport_processus(self.chemin)
      if not (transport) then
        return nil, err
      end
    end
    self.transport = transport
    self.uci = Uci.nouveau(transport)
    local ok, err = self.uci:demarrer()
    if not (ok) then
      self.uci:arreter()
      self.uci, self.transport = nil, nil
      return nil, err
    end
    self.uci:niveau(self.niveau)
    self.prete = true
    return true
  end,
  disponible = function(self)
    return self.prete and self.uci ~= nil
  end,
  reflechir = function(self, position, rappel)
    if not (self:disponible()) then
      return nil, "moteur non démarré"
    end
    self:annuler()
    self.annule = false
    self.rappel = rappel
    self.sondages = 0
    local coups = (position and position.coups_uci) or { }
    local fen = position and position.fen
    self.uci:position(coups, fen)
    self.uci:chercher()
    self:planifier()
    return true
  end,
  annuler = function(self)
    self.annule = true
    if self.tache and self.uimanager then
      self.uimanager:unschedule(self.tache)
    end
    self.tache = nil
    self.rappel = nil
    return nil
  end,
  fermer = function(self)
    self:annuler()
    if self.uci then
      self.uci:arreter()
      self.uci = nil
    end
    self.transport = nil
    self.prete = false
    return nil
  end,
  planifier = function(self)
    self.tache = function()
      return self:sonder()
    end
    if self.uimanager then
      self.uimanager:scheduleIn(self.intervalle, self.tache)
    else
      self:tache()
    end
    return true
  end,
  sonder = function(self)
    if self.annule or not self.uci then
      return 
    end
    self.tache = nil
    local coup = self.uci:sonder()
    if coup then
      local r
      r, self.rappel = self.rappel, nil
      if r then
        r(coup)
      end
      return true
    end
    self.sondages = self.sondages + 1
    if self.sondages >= self.max_sondages then
      local r
      r, self.rappel = self.rappel, nil
      if r then
        r(nil)
      end
      return true
    end
    self:planifier()
    return true
  end
}
return AdversaireUci
