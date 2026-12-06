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
    delai_min = opts.delai_min or 300,
    relances = (function()
      if opts.relances == nil then
        return 1
      else
        return opts.relances
      end
    end)(),
    relances_faites = 0,
    horloge = opts.horloge,
    coups_ref = nil,
    fen_ref = nil,
    chess960_ref = false,
    debut = nil,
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
    self.relances_faites = 0
    self.debut = (self:_horloge())()
    self.coups_ref = (position and position.coups_uci) or { }
    self.fen_ref = position and position.fen
    self.chess960_ref = (position and position.chess960) and true or false
    self:lancer_recherche()
    return true
  end,
  lancer_recherche = function(self)
    self.uci:chess960(self.chess960_ref)
    self.uci:position(self.coups_ref, self.fen_ref)
    self.uci:chercher()
    self:planifier()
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
    self:lancer_recherche()
    local logger
    ok, logger = pcall(require, "logger")
    if ok and logger and logger.warn then
      logger.warn("adversaire UCI : moteur relance apres la mort du processus")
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
    if coup then
      self:rendre(coup)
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
  rendre = function(self, coup)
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
        return self:_rendre(r, coup, duree, reste)
      end
      self.tache = action
      if self.uimanager then
        return self.uimanager:scheduleIn(reste / 1000, action)
      else
        return self:_rendre(r, coup, duree, 0)
      end
    else
      return self:_rendre(r, coup, duree, 0)
    end
  end,
  _rendre = function(self, r, coup, duree, delai_ajoute)
    self.tache = nil
    if self.annule then
      return 
    end
    local ok, logger = pcall(require, "logger")
    if ok and logger then
      local msg = "adversaire : coup rendu en " .. tostring(duree) .. " ms"
      if delai_ajoute > 0 then
        msg = msg .. " (delai ajoute " .. tostring(delai_ajoute) .. " ms)"
      end
      logger.dbg(msg)
    end
    return r(coup)
  end
}
return AdversaireUci
