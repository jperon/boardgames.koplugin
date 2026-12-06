local Uci = require("bg_uci")
local defaut_uimanager
defaut_uimanager = function()
  local ok, u = pcall(require, "ui/uimanager")
  return ok and u or nil
end
local Session = { }
Session.nouveau = function(opts)
  if opts == nil then
    opts = { }
  end
  local s = {
    chemin = opts.chemin or Uci.localiser_binaire(),
    uimanager = opts.uimanager or defaut_uimanager(),
    intervalle = opts.intervalle or 0.05,
    max_sondages = opts.max_sondages or 400,
    relances = (function()
      if opts.relances == nil then
        return 1
      else
        return opts.relances
      end
    end)(),
    relances_faites = 0,
    delai_min = opts.delai_min or 0,
    horloge = opts.horloge,
    uci = opts.uci,
    transport = opts.transport,
    prete = false,
    annule = false,
    tache = nil,
    rappel = nil,
    sondages = 0,
    debut = nil,
    apres_demarrage = opts.apres_demarrage,
    preparer = opts.preparer,
    traiter = opts.traiter,
    livrer = opts.livrer
  }
  setmetatable(s, {
    __index = Session.methodes
  })
  return s
end
Session.methodes = {
  _horloge = function(self)
    if self.horloge then
      return self.horloge
    end
    do
      local ok, time = pcall(require, "ui/time")
      if ok and time and time.now and time.to_ms then
        self.horloge = function()
          return time.to_ms(time.now())
        end
      else
        self.horloge = function()
          return os.time() * 1000 + (os.clock() % 1) * 1000
        end
      end
    end
    return self.horloge
  end,
  demarrer = function(self)
    if self.prete then
      return true
    end
    if self.uci then
      self.prete = true
      if self.apres_demarrage then
        self:apres_demarrage()
      end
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
    if self.apres_demarrage then
      self:apres_demarrage()
    end
    self.prete = true
    return true
  end,
  disponible = function(self)
    return self.prete and self.uci ~= nil
  end,
  lancer = function(self, rappel)
    self:annuler()
    self.annule = false
    self.rappel = rappel
    self.sondages = 0
    self.relances_faites = 0
    self.debut = (self:_horloge())()
    self:preparer()
    return true
  end,
  redemarrer = function(self)
    if self.transport and self.transport.fermer then
      self.transport:fermer()
    end
    self.uci, self.transport, self.prete = nil, nil, false
    local ok, err = self:demarrer()
    if not (ok) then
      self:rendre(nil)
      return false
    end
    self.sondages = 0
    self:preparer()
    local logger
    ok, logger = pcall(require, "logger")
    if ok and logger and logger.warn then
      logger.warn("moteur relance apres la mort du processus")
    end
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
    local resultat = self.traiter and self:traiter(coup)
    if resultat ~= nil then
      self:rendre(resultat)
      return true
    end
    if self.relances_faites < self.relances and self.transport and self.transport.mort and self.transport:mort() then
      self.relances_faites = self.relances_faites + 1
      if self:redemarrer() then
        return true
      end
    end
    self.sondages = self.sondages + 1
    if self.sondages >= self.max_sondages then
      self:rendre(nil)
      return true
    end
    self:planifier()
    return true
  end,
  rendre = function(self, resultat)
    local r
    r, self.rappel = self.rappel, nil
    if not (r) then
      return 
    end
    local duree = math.floor((self:_horloge())() - self.debut)
    if self.delai_min > 0 and duree < self.delai_min then
      local reste = self.delai_min - duree
      local action
      action = function()
        return self:_livrer(r, resultat, duree, reste)
      end
      self.tache = action
      if self.uimanager then
        return self.uimanager:scheduleIn(reste / 1000, action)
      else
        return self:_livrer(r, resultat, duree, 0)
      end
    else
      return self:_livrer(r, resultat, duree, 0)
    end
  end,
  _livrer = function(self, r, resultat, duree, delai_ajoute)
    self.tache = nil
    if self.annule then
      return 
    end
    if self.livrer then
      return self:livrer(r, resultat, duree, delai_ajoute)
    else
      return r(resultat)
    end
  end
}
return Session
