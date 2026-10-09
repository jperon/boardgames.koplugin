do
  local _with_0 = { }
  _with_0.nouveau = function(opts)
    if opts == nil then
      opts = { }
    end
    local m = {
      envoyees = { },
      file = { },
      ferme = false,
      meilleur_coup = opts.meilleur_coup or "e2e4",
      ponder = opts.ponder,
      ignorer_go = opts.ignorer_go or false
    }
    if m.ponder == nil and m.meilleur_coup ~= "(none)" then
      m.ponder = "e7e5"
    end
    setmetatable(m, {
      __index = _with_0.methodes
    })
    return m
  end
  _with_0.methodes = {
    ecrire = function(self, ligne)
      self.envoyees[#self.envoyees + 1] = ligne
      if self.ferme then
        return 
      end
      local commande = (ligne:match("^%s*(.-)%s*$")) or ""
      if commande == "uci" then
        self:pousser("id name FauxMoteur 1.0")
        self:pousser("id author tests")
        return self:pousser("uciok")
      elseif commande == "isready" then
        return self:pousser("readyok")
      elseif (commande:match("^go")) and not self.ignorer_go then
        self:pousser("info depth 1 seldepth 1 nodes 42 time 10")
        return self:pousser(self:ligne_bestmove())
      end
    end,
    pousser = function(self, ligne)
      self.file[#self.file + 1] = ligne
    end,
    ligne_bestmove = function(self)
      if self.ponder then
        return "bestmove " .. tostring(self.meilleur_coup) .. " ponder " .. tostring(self.ponder)
      else
        return "bestmove " .. tostring(self.meilleur_coup)
      end
    end,
    lire = function(self)
      if self.ferme then
        return { }
      end
      local lignes = self.file
      self.file = { }
      return lignes
    end,
    fermer = function(self)
      self.ferme = true
    end
  }
  return _with_0
end
