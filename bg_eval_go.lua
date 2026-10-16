local Analyse = require("bg_analyse")
local AiGo = require("ai_go")
local sort
sort = table.sort
local BUDGETS = {
  [9] = 300,
  [13] = 500,
  [19] = 800
}
local BUDGET_DEFAUT = 300
local vers_2d
vers_2d = function(position)
  local P, n = position.p, position.taille
  if not (P and n) then
    return { }
  end
  local lignes = { }
  for y = 1, n do
    local ligne = { }
    for x = 1, n do
      ligne[x] = P[(y - 1) * n + x]
    end
    lignes[y] = ligne
  end
  return lignes
end
local EvalGo = { }
EvalGo.__index = EvalGo
EvalGo.BUDGETS = BUDGETS
EvalGo.nouveau = function(opts)
  if opts == nil then
    opts = { }
  end
  local echelle = opts.echelle or 6.5
  return setmetatable({
    uim = opts.uimanager,
    tranche = opts.tranche or 100,
    budget_ms = opts.budget_ms,
    niveau = opts.niveau,
    echelle = echelle,
    coup_vers_brut = opts.coup_vers_brut,
    fabrique = opts.moteur or AiGo.moteur,
    horloge = opts.horloge,
    moteur = nil,
    demande = nil,
    rappel = nil,
    tache = nil,
    pret = nil,
    ferme = false
  }, EvalGo)
end
EvalGo.uim_reel = function(self)
  self.uim = self.uim or require("ui/uimanager")
  return self.uim
end
EvalGo.budget = function(self)
  if self.budget_ms then
    return self.budget_ms
  end
  local n = self.demande and self.demande.position and self.demande.position.taille
  return BUDGETS[n] or BUDGET_DEFAUT
end
EvalGo.marge = function(position)
  if not (position) then
    return nil
  end
  local m = AiGo.marge(position)
  if not (m) then
    return nil
  end
  if position.joueur == 2 then
    return -m
  else
    return m
  end
end
EvalGo.wp_marge = function(self, marge)
  return Analyse.wp_depuis_score((marge or 0), self.echelle)
end
EvalGo.evaluer = function(self, demande, rappel)
  self:annuler()
  self.ferme = false
  self.demande = demande
  self.rappel = rappel
  local position = demande.position
  if position and position.adversaire_a_passe and #position:coups() <= 1 then
    self.pret = {
      meilleur = nil,
      wp = self:wp_marge(self.marge(position)),
      second_wp = nil,
      terminale = true
    }
    self:programmer()
    return true
  end
  self.pret = nil
  local travail
  if type(position) == "table" and position.taille then
    travail = AiGo.nouveau({
      taille = position.taille,
      plateau = vers_2d(position),
      joueur = position.joueur,
      vues = position.vues,
      komi = position.komi,
      graine = position.graine,
      adversaire_a_passe = position.adversaire_a_passe
    })
  else
    travail = position
  end
  self.moteur = self.fabrique(travail, self.niveau, self.horloge)
  if self.moteur then
    self.moteur.temps = self:budget()
  end
  self:programmer()
  return true
end
EvalGo.programmer = function(self)
  self.tache = function()
    return self:avancer_tranche()
  end
  return (self:uim_reel()):scheduleIn(0, self.tache)
end
EvalGo.avancer_tranche = function(self)
  self.tache = nil
  if self.ferme then
    return 
  end
  if self.pret then
    self:rendre_pret()
    return 
  end
  if not (self.moteur) then
    return 
  end
  local fini = self.moteur:avancer(self.tranche)
  if fini then
    return self:rendre(self:classement())
  else
    return self:programmer()
  end
end
EvalGo.classement = function(self)
  local liste
  do
    local _accum_0 = { }
    local _len_0 = 1
    local _list_0 = (self.moteur:classement())
    for _index_0 = 1, #_list_0 do
      local e = _list_0[_index_0]
      if e.coup ~= 0 then
        _accum_0[_len_0] = e
        _len_0 = _len_0 + 1
      end
    end
    liste = _accum_0
  end
  local moyenne
  moyenne = function(e)
    return e.moyenne or -1e18
  end
  sort(liste, function(a, b)
    if a.visites ~= b.visites then
      return a.visites > b.visites
    else
      return moyenne(a) > moyenne(b)
    end
  end)
  return liste
end
EvalGo.rendre_pret = function(self)
  local pret
  pret, self.pret = self.pret, nil
  local rappel = self.rappel
  self.rappel = nil
  if rappel and not self.ferme then
    rappel(pret)
  end
  return true
end
EvalGo.rendre = function(self, liste)
  local rappel = self.rappel
  self.rappel = nil
  self.moteur = nil
  if not (rappel and not self.ferme) then
    return 
  end
  local position = self.demande.position
  local wp_de
  wp_de = function(e)
    return self:wp_marge(e and e.moyenne)
  end
  if not liste or #liste == 0 then
    return rappel({
      meilleur = self.coup_vers_brut(0, position),
      wp = self:wp_marge(self.marge(position)),
      second_wp = nil,
      terminale = false
    })
  end
  local meilleur = liste[1]
  return rappel({
    meilleur = self.coup_vers_brut(meilleur.coup, position),
    wp = wp_de(meilleur),
    second_wp = (function()
      if #liste > 1 then
        return wp_de(liste[2])
      else
        return nil
      end
    end)(),
    terminale = false
  })
end
EvalGo.annuler = function(self)
  self.moteur = nil
  self.pret = nil
  self.rappel = nil
  self:deprogrammer()
  return true
end
EvalGo.deprogrammer = function(self)
  if self.tache then
    local u = self:uim_reel()
    if u.unschedule then
      u:unschedule(self.tache)
    end
    self.tache = nil
  end
  return true
end
EvalGo.fermer = function(self)
  self:annuler()
  self.ferme = true
  return true
end
return EvalGo
