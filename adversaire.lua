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
    echeance = nil,
    tranche = opts.tranche or 100,
    horloge = opts.horloge
  }, Adversaire)
end
Adversaire._uim = function(self)
  self.uim = self.uim or require("ui/uimanager")
  return self.uim
end
Adversaire._horloge = function(self)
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
end
Adversaire.reflechir = function(self, position, rappel)
  self:annuler()
  self.ferme = false
  self.position = position
  self.rappel = rappel
  local h = self:_horloge()
  self.recherche = Recherche.nouveau(position, {
    niveau = self.niveau,
    horloge = h
  })
  self.debut = h()
  self.echeance = self.debut + self.recherche.temps
  return self:programmer(0)
end
Adversaire.programmer = function(self, delai_ms)
  if delai_ms == nil then
    delai_ms = 0
  end
  self.tache = self:_uim():scheduleIn(delai_ms / 1000, function()
    return self:avancer_tranche()
  end)
end
Adversaire.avancer_tranche = function(self)
  self.tache = nil
  if self.ferme or not self.recherche then
    return 
  end
  local fini, coup = self.recherche:avancer(self.tranche)
  local h = (self.horloge)()
  if not fini and h >= self.echeance then
    self.recherche.stop = true
    fini, coup = self.recherche:avancer(0)
  end
  if fini then
    local rappel = self.rappel
    self.rappel = nil
    self.recherche = nil
    if rappel then
      local duree_ms = math.floor(h - self.debut)
      local ok, logger = pcall(require, "logger")
      if ok and logger then
        logger.dbg("adversaire : coup rendu en", duree_ms, "ms")
      end
      return rappel(coup)
    end
  else
    return self:programmer(0)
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
