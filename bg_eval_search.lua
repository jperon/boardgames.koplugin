local Analyse = require("bg_analyse")
local Recherche = require("bg_search")
local sort
sort = table.sort
local EvalSearch = { }
EvalSearch.__index = EvalSearch
EvalSearch.nouveau = function(opts)
  if opts == nil then
    opts = { }
  end
  return setmetatable({
    uim = opts.uimanager,
    tranche = opts.tranche or 100,
    niveau = opts.niveau,
    profondeur = opts.profondeur,
    echelle = opts.echelle or 100,
    coup_vers_brut = opts.coup_vers_brut,
    horloge = opts.horloge,
    recherche = nil,
    demande = nil,
    rappel = nil,
    tache = nil,
    pret = nil,
    ferme = false
  }, EvalSearch)
end
EvalSearch.uim_reel = function(self)
  self.uim = self.uim or require("ui/uimanager")
  return self.uim
end
EvalSearch.evaluer = function(self, demande, rappel)
  self:annuler()
  self.ferme = false
  self.demande = demande
  self.rappel = rappel
  local position = demande.position
  local f = position:fin()
  if f ~= nil then
    self.pret = {
      meilleur = nil,
      wp = (function()
        if f > 0 then
          return 1
        elseif f < 0 then
          return 0
        else
          return 0.5
        end
      end)(),
      second_wp = nil,
      terminale = true
    }
    self:programmer()
    return true
  end
  self.pret = nil
  self.recherche = Recherche.scores_nouveau(position, {
    niveau = self.niveau,
    profondeur = self.profondeur,
    horloge = self.horloge,
    elaguer = true
  })
  self:programmer()
  return true
end
EvalSearch.programmer = function(self)
  self.tache = function()
    return self:avancer_tranche()
  end
  return (self:uim_reel()):scheduleIn(0, self.tache)
end
EvalSearch.avancer_tranche = function(self)
  self.tache = nil
  if self.ferme then
    return 
  end
  if self.pret then
    local pret
    pret, self.pret = self.pret, nil
    local rappel = self.rappel
    self.rappel = nil
    if rappel and not self.ferme then
      rappel(pret)
    end
    return 
  end
  if not (self.recherche) then
    return 
  end
  local fini, scores = self.recherche:avancer_scores(self.tranche)
  if fini then
    self.recherche = nil
    return self:rendre(scores)
  else
    return self:programmer()
  end
end
EvalSearch.rendre = function(self, scores)
  local rappel = self.rappel
  self.rappel = nil
  if not (rappel and not self.ferme) then
    return 
  end
  local tri
  do
    local _accum_0 = { }
    local _len_0 = 1
    local _list_0 = (scores or { })
    for _index_0 = 1, #_list_0 do
      local s = _list_0[_index_0]
      _accum_0[_len_0] = s
      _len_0 = _len_0 + 1
    end
    tri = _accum_0
  end
  sort(tri, function(a, b)
    return a.score > b.score
  end)
  if #tri == 0 then
    return rappel({
      meilleur = nil,
      wp = 0.5,
      second_wp = nil,
      terminale = true
    })
  end
  local meilleur = tri[1]
  return rappel({
    meilleur = self.coup_vers_brut(meilleur.coup, self.demande.position),
    wp = Analyse.wp_depuis_score(meilleur.score, self.echelle),
    second_wp = (function()
      if #tri > 1 then
        return Analyse.wp_depuis_score(tri[2].score, self.echelle)
      else
        return nil
      end
    end)(),
    terminale = false
  })
end
EvalSearch.annuler = function(self)
  self.recherche = nil
  self.pret = nil
  self.rappel = nil
  self:deprogrammer()
  return true
end
EvalSearch.deprogrammer = function(self)
  if self.tache then
    local u = self:uim_reel()
    if u.unschedule then
      u:unschedule(self.tache)
    end
    self.tache = nil
  end
  return true
end
EvalSearch.fermer = function(self)
  self:annuler()
  self.ferme = true
  return true
end
return EvalSearch
