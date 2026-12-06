local Session = require("bg_uci_session")
local Analyse = require("bg_analyse")
local EvalUci = { }
local PROFONDEUR_DEFAUT = 16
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
  evaluer = function(self, demande, rappel)
    if not (self:demarrer()) then
      return nil, "moteur non démarré"
    end
    self.demande_ref = demande
    return self:lancer(rappel)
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
  end
}
setmetatable(EvalUci.methodes, {
  __index = Session.methodes
})
EvalUci.nouveau = function(opts)
  if opts == nil then
    opts = { }
  end
  local e = Session.nouveau({
    chemin = opts.chemin,
    uimanager = opts.uimanager,
    transport = opts.transport,
    uci = opts.uci,
    intervalle = opts.intervalle,
    max_sondages = opts.max_sondages,
    relances = opts.relances,
    preparer = function(self)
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
      return self:planifier()
    end,
    traiter = function(self, coup)
      if not (coup ~= nil or self.uci:fin()) then
        return nil
      end
      return self:resultat(coup)
    end,
    livrer = function(self, r, resultat)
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
  })
  e.profondeur = opts.profondeur or PROFONDEUR_DEFAUT
  e.temps = opts.temps
  e.multipv = opts.multipv or 2
  e.demande_ref = nil
  setmetatable(e, {
    __index = EvalUci.methodes
  })
  return e
end
return EvalUci
