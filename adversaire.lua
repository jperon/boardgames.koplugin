local Recherche = require("bg_search")
local Adversaire = { }
Adversaire.__index = Adversaire
Adversaire.nouveau = function(opts)
  if opts == nil then
    opts = { }
  end
  return setmetatable({
    niveau = opts.niveau or 5,
    uim = opts.uim,
    position = nil,
    recherche = nil,
    rappel = nil,
    tache = nil,
    ferme = false,
    debut = nil,
    tranche = opts.tranche or 25
  }, Adversaire)
end
Adversaire._uim = function(self)
  self.uim = self.uim or require("ui/uimanager")
  return self.uim
end
Adversaire.reflechir = function(self, position, rappel)
  self:annuler()
  self.ferme = false
  self.position = position
  self.rappel = rappel
  self.recherche = Recherche.nouveau(position, {
    niveau = self.niveau
  })
  self.debut = os.clock()
  return self:programmer(self.tranche)
end
Adversaire.programmer = function(self, ms)
  self.tache = self:_uim():scheduleIn(ms / 1000, function()
    return self:avancer_tranche()
  end)
end
Adversaire.avancer_tranche = function(self)
  self.tache = nil
  if self.ferme or not self.recherche then
    return 
  end
  local fini, coup = self.recherche:avancer(self.tranche)
  if fini then
    local rappel = self.rappel
    self.rappel = nil
    self.recherche = nil
    if rappel then
      local duree_ms = math.floor((os.clock() - self.debut) * 1000)
      local ok, logger = pcall(require, "logger")
      if ok and logger then
        logger:dbg("adversaire : coup rendu en", duree_ms, "ms")
      end
      return rappel(coup)
    end
  else
    return self:programmer(self.tranche)
  end
end
Adversaire.annuler = function(self)
  self.recherche = nil
  self.rappel = nil
  self:_deprogrammer()
  return true
end
Adversaire._deprogrammer = function(self)
  if self.tache then
    local u = self:_uim()
    if u.unschedule then
      u:unschedule(self.tache)
    end
    self.tache = nil
  end
  return true
end
Adversaire.fermer = function(self)
  self:annuler()
  self.ferme = true
  return true
end
return Adversaire
