local Session = require("bg_uci_session")
local AdversaireUci = { }
AdversaireUci.methodes = {
  reflechir = function(self, position, rappel)
    if not (self:disponible()) then
      return nil, "moteur non démarré"
    end
    self.coups_ref = (position and position.coups_uci) or { }
    self.fen_ref = position and position.fen
    self.chess960_ref = (position and position.chess960) and true or false
    return self:lancer(rappel)
  end
}
setmetatable(AdversaireUci.methodes, {
  __index = Session.methodes
})
AdversaireUci.nouveau = function(opts)
  if opts == nil then
    opts = { }
  end
  local a = Session.nouveau({
    chemin = opts.chemin,
    uimanager = opts.uimanager,
    transport = opts.transport,
    uci = opts.uci,
    intervalle = opts.intervalle,
    max_sondages = opts.max_sondages,
    relances = opts.relances,
    horloge = opts.horloge,
    delai_min = opts.delai_min or 300,
    apres_demarrage = function(self)
      return self.uci:niveau(self.niveau)
    end,
    preparer = function(self)
      self.uci:chess960(self.chess960_ref)
      self.uci:position(self.coups_ref, self.fen_ref)
      self.uci:chercher()
      return self:planifier()
    end,
    traiter = function(self, coup)
      return coup
    end,
    livrer = function(self, r, coup, duree, delai_ajoute)
      local ok, logger = pcall(require, "logger")
      if ok and logger and logger.dbg then
        local msg = "adversaire : coup rendu en " .. tostring(duree) .. " ms"
        if delai_ajoute > 0 then
          msg = msg .. " (delai ajoute " .. tostring(delai_ajoute) .. " ms)"
        end
        logger.dbg(msg)
      end
      return r(coup)
    end
  })
  a.niveau = opts.niveau or 5
  a.coups_ref = nil
  a.fen_ref = nil
  a.chess960_ref = false
  setmetatable(a, {
    __index = AdversaireUci.methodes
  })
  return a
end
return AdversaireUci
