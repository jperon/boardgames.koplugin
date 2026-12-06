local Uci = require("bg_uci")
local Analyse = require("bg_analyse")
local defaut_uimanager
defaut_uimanager = function()
  local ok, u = pcall(require, "ui/uimanager")
  return ok and u or nil
end
local EvalUci = { }
local PROFONDEUR_DEFAUT = 16
EvalUci.nouveau = function(opts)
  if opts == nil then
    opts = { }
  end
  local e = {
    chemin = opts.chemin or Uci.localiser_binaire(),
    uimanager = opts.uimanager or defaut_uimanager(),
    profondeur = opts.profondeur or PROFONDEUR_DEFAUT,
    temps = opts.temps,
    multipv = opts.multipv or 2,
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
    demande_ref = nil,
    uci = opts.uci,
    transport = opts.transport,
    prete = false,
    annule = false,
    tache = nil,
    rappel = nil,
    sondages = 0
  }
  setmetatable(e, {
    __index = EvalUci.methodes
  })
  return e
end
EvalUci.wp = function(info)
  if not (type(info) == "table") then
    return nil
  end
  if info.mat then
    return (info.mat > 0) and 1 or 0
  end
  if info.cp then
    return Analyse.wp_depuis_cp(info.cp)
  end
  return nil
end
EvalUci.methodes = {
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
    self.prete = true
    return true
  end,
  disponible = function(self)
    return self.prete and self.uci ~= nil
  end,
  evaluer = function(self, demande, rappel)
    if not (self:demarrer()) then
      return nil, "moteur non démarré"
    end
    self:annuler()
    self.annule = false
    self.rappel = rappel
    self.sondages = 0
    self.relances_faites = 0
    self.demande_ref = demande
    self:lancer_evaluation()
    return true
  end,
  lancer_evaluation = function(self)
    local demande = self.demande_ref
    local coups = (demande and demande.coups_uci) or { }
    local position = demande and demande.position
    local fen = demande and demande.fen
    if fen == nil and type(position) == "table" then
      fen = position.fen
    end
    local chess960 = demande and demande.chess960
    if chess960 == nil and type(position) == "table" then
      chess960 = position.chess960
    end
    self.uci:chess960(chess960 and true or false)
    self.uci:multipv(self.multipv)
    self.uci:position(coups, fen)
    if self.temps then
      self.uci.movetime = self.temps
      self.uci:chercher_profondeur()
    else
      self.uci:chercher_profondeur(self.profondeur)
    end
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
    self:lancer_evaluation()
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
    if coup ~= nil or self.uci:fin() then
      self:rendre(self:resultat(coup))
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
  resultat = function(self, coup)
    local fin = self.uci:fin()
    if fin == "mate" then
      return {
        meilleur = nil,
        wp = 0,
        second_wp = nil,
        terminale = true
      }
    end
    if fin == "pat" then
      return {
        meilleur = nil,
        wp = 0.5,
        second_wp = nil,
        terminale = true
      }
    end
    local infos = self.uci:infos()
    local premiere = infos[1]
    if not (premiere) then
      return nil
    end
    return {
      meilleur = (premiere.pv and premiere.pv[1]) or coup,
      wp = EvalUci.wp(premiere),
      second_wp = EvalUci.wp(infos[2]),
      terminale = false
    }
  end,
  rendre = function(self, resultat)
    local r
    r, self.rappel = self.rappel, nil
    if not (r) then
      return 
    end
    local ok, logger = pcall(require, "logger")
    if ok and logger and logger.dbg then
      if resultat then
        logger.dbg("analyse : wp " .. tostring(tostring(resultat.wp)) .. ", meilleur " .. tostring(tostring(resultat.meilleur)))
      else
        logger.dbg("analyse : le moteur n'a pas répondu")
      end
    end
    return r(resultat)
  end
}
return EvalUci
