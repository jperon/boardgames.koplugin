local Fond = { }
Fond.__index = Fond
local remove
remove = table.remove
local trait_par_defaut
trait_par_defaut = function(k)
  if k % 2 == 0 then
    return 1
  else
    return 2
  end
end
local vrai
vrai = function(f)
  if not (f) then
    return false
  end
  local ok, v = pcall(f)
  return (ok and v) and true or false
end
Fond.nouveau = function(opts)
  if opts == nil then
    opts = { }
  end
  opts = opts or { }
  return setmetatable({
    def = opts.def or false,
    source_eval = opts.evaluateur,
    evaluateur = nil,
    uim = opts.uimanager,
    actif = opts.actif or (function()
      return true
    end),
    occupe = opts.occupe or (function()
      return false
    end),
    apres_eval = opts.apres_eval,
    intervalle = opts.intervalle or 0.5,
    entrees = { },
    file = { },
    en_cours = nil,
    generation = 0,
    tache = nil,
    ferme = false
  }, Fond)
end
Fond.evaluateur_effectif = function(self)
  if not (self.evaluateur == nil) then
    return self.evaluateur
  end
  local source = self.source_eval
  local ev = source
  if type(source) == "function" then
    local ok, cree = pcall(source)
    ev = (ok and cree) or nil
  end
  self.evaluateur = ev
  return self.evaluateur
end
Fond.enregistrer = function(self)
  if self.ferme then
    return true
  end
  local def = self.def
  if not (def and def.coups) then
    return true
  end
  local ok, coups = pcall((function()
    return def.coups()
  end))
  if not (ok and type(coups) == "table") then
    return true
  end
  local n = #coups
  self:invalider(coups)
  local entree = self.entrees[n]
  if entree and (entree.eval or entree.echec) then
    return self:relancer()
  end
  local trait
  if def.joueur_au_trait then
    local t = nil
    local ok_t, v_t = pcall((function()
      return def.joueur_au_trait()
    end))
    if ok_t and v_t then
      t = v_t
    end
    trait = t or trait_par_defaut(n)
  else
    trait = trait_par_defaut(n)
  end
  local materiel = nil
  if def.materiel then
    local ok1, v1 = pcall((function()
      return def.materiel(n, 1)
    end))
    local ok2, v2 = pcall((function()
      return def.materiel(n, 2)
    end))
    if ok1 and ok2 then
      materiel = {
        v1,
        v2
      }
    end
  end
  local position = nil
  local source_position = def.position_copie or def.position_ia
  if source_position then
    local ok_p, p = pcall((function()
      return source_position()
    end))
    if ok_p and p ~= nil then
      position = p
    end
  end
  self.entrees[n] = {
    k = n,
    coups = (function()
      local _accum_0 = { }
      local _len_0 = 1
      for _index_0 = 1, #coups do
        local c = coups[_index_0]
        _accum_0[_len_0] = c
        _len_0 = _len_0 + 1
      end
      return _accum_0
    end)(),
    trait = trait,
    materiel = materiel,
    position = position,
    eval = nil,
    tentatives = 0,
    echec = false
  }
  self.file[#self.file + 1] = n
  self:relancer()
  return true
end
Fond.invalider = function(self, coups)
  local n = #coups
  for k, entree in pairs(self.entrees) do
    local prefixe = true
    if #entree.coups > n then
      prefixe = false
    else
      for i = 1, #entree.coups do
        if entree.coups[i] ~= coups[i] then
          prefixe = false
          break
        end
      end
    end
    if not (prefixe) then
      self.entrees[k] = nil
      self:retirer_file(k)
    end
  end
  if self.en_cours and not self.entrees[self.en_cours] then
    self:annuler_evaluation()
  end
  return true
end
Fond.retirer_file = function(self, k)
  local i = 1
  while i <= #self.file do
    if self.file[i] == k then
      remove(self.file, i)
    else
      i = i + 1
    end
  end
  return true
end
Fond.en_file = function(self, k)
  local _list_0 = self.file
  for _index_0 = 1, #_list_0 do
    local j = _list_0[_index_0]
    if j == k then
      return true
    end
  end
  return false
end
Fond.annuler_evaluation = function(self)
  self.en_cours = nil
  local ev = self:evaluateur_effectif()
  if ev and ev.annuler then
    pcall((function()
      return ev:annuler()
    end))
  end
  self.generation = self.generation + 1
  return true
end
Fond.relancer = function(self)
  if self.ferme then
    return true
  end
  self:deprogrammer()
  self.tache = function()
    return self:avancer()
  end
  if self.uim then
    self.uim:scheduleIn(0, self.tache)
  end
  return true
end
Fond.attendre = function(self)
  if self.ferme then
    return true
  end
  self:deprogrammer()
  self.tache = function()
    return self:avancer()
  end
  if self.uim then
    self.uim:scheduleIn(self.intervalle, self.tache)
  end
  return true
end
Fond.deprogrammer = function(self)
  if self.tache and self.uim and self.uim.unschedule then
    self.uim:unschedule(self.tache)
  end
  self.tache = nil
  return true
end
Fond.avancer = function(self)
  self.tache = nil
  if self.ferme then
    return true
  end
  if not (vrai(self.actif)) then
    self:attendre()
    return true
  end
  if vrai(self.occupe) then
    self:attendre()
    return true
  end
  if self.en_cours then
    return true
  end
  local k = self:suivant()
  if k == nil then
    return true
  end
  self:lancer(k)
  return true
end
Fond.suivant = function(self)
  while #self.file > 0 do
    local k = remove(self.file, 1)
    local entree = self.entrees[k]
    if entree and not entree.eval and not entree.echec then
      return k
    end
  end
  return nil
end
Fond.lancer = function(self, k)
  local entree = self.entrees[k]
  if not (entree) then
    return true
  end
  local ev = self:evaluateur_effectif()
  if not (ev) then
    entree.echec = true
    return self:relancer()
  end
  local demande = {
    k = k,
    coups_uci = (function()
      local _accum_0 = { }
      local _len_0 = 1
      local _list_0 = entree.coups
      for _index_0 = 1, #_list_0 do
        local c = _list_0[_index_0]
        _accum_0[_len_0] = c
        _len_0 = _len_0 + 1
      end
      return _accum_0
    end)(),
    position = entree.position
  }
  local generation = self.generation
  local fond = self
  local ok, rendu, err_e = pcall((function()
    return ev:evaluer(demande, function(r)
      return fond:recevoir(k, generation, r)
    end)
  end))
  if ok and rendu ~= false and (rendu ~= nil or err_e == nil) then
    self.en_cours = k
    return true
  end
  entree.echec = true
  self:relancer()
  return true
end
Fond.recevoir = function(self, k, generation, resultat)
  if self.ferme then
    return true
  end
  if generation ~= self.generation then
    return true
  end
  local entree = self.entrees[k]
  if not (entree) then
    if self.en_cours == k then
      self.en_cours = nil
    end
    return self:relancer()
  end
  self.en_cours = nil
  if resultat == nil then
    entree.tentatives = entree.tentatives + 1
    if entree.tentatives <= 1 then
      if not (self:en_file(k)) then
        self.file[#self.file + 1] = k
      end
    else
      entree.echec = true
    end
  else
    entree.eval = resultat
    self:prevenir()
  end
  self:relancer()
  return true
end
Fond.prevenir = function(self)
  if self.ferme then
    return true
  end
  if self.apres_eval then
    pcall(self.apres_eval)
  end
  return true
end
Fond.evals_pour = function(self, coups)
  coups = coups or { }
  local n = #coups
  local evals, traits, materiaux = { }, { }, { }
  local complet = true
  for k = 0, n do
    local _continue_0 = false
    repeat
      local entree = self.entrees[k]
      if entree and entree.eval and #entree.coups == k then
        local meme = true
        for i = 1, k do
          if entree.coups[i] ~= coups[i] then
            meme = false
            break
          end
        end
        if meme then
          evals[k + 1] = entree.eval
          traits[k + 1] = entree.trait
          materiaux[k + 1] = entree.materiel
          _continue_0 = true
          break
        end
      end
      complet = false
      _continue_0 = true
    until true
    if not _continue_0 then
      break
    end
  end
  return {
    evals = evals,
    traits = traits,
    materiaux = materiaux,
    complet = complet
  }
end
Fond.en_attente = function(self)
  local n = 0
  local _list_0 = self.file
  for _index_0 = 1, #_list_0 do
    local k = _list_0[_index_0]
    local e = self.entrees[k]
    if e and not e.eval and not e.echec then
      n = n + 1
    end
  end
  return n
end
Fond.fermer = function(self)
  if self.ferme then
    return true
  end
  self.ferme = true
  if self.en_cours then
    self:annuler_evaluation()
  end
  self:deprogrammer()
  local ev = self.evaluateur
  if ev and ev.fermer then
    pcall((function()
      return ev:fermer()
    end))
  end
  self.entrees = { }
  self.file = { }
  self.evaluateur = nil
  self.source_eval = nil
  self.en_cours = nil
  return true
end
return Fond
