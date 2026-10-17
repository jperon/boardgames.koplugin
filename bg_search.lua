local abs, huge, max, min
do
  local _obj_0 = math
  abs, huge, max, min = _obj_0.abs, _obj_0.huge, _obj_0.max, _obj_0.min
end
local clock
clock = os.clock
local create, resume, yield, status
do
  local _obj_0 = coroutine
  create, resume, yield, status = _obj_0.create, _obj_0.resume, _obj_0.yield, _obj_0.status
end
local sort, insert
do
  local _obj_0 = table
  sort, insert = _obj_0.sort, _obj_0.insert
end
local MAT = 1000000
local TT_MAX = 200000
local QMAX = 6
local INF = 1e9
local NIVEAUX = {
  {
    profondeur = 1,
    temps = 100,
    bruit = 150
  },
  {
    profondeur = 2,
    temps = 150,
    bruit = 100
  },
  {
    profondeur = 2,
    temps = 200,
    bruit = 60
  },
  {
    profondeur = 3,
    temps = 300,
    bruit = 30
  },
  {
    profondeur = 4,
    temps = 500,
    bruit = 10
  },
  {
    profondeur = 5,
    temps = 800,
    bruit = 0
  },
  {
    profondeur = 6,
    temps = 1200,
    bruit = 0
  },
  {
    profondeur = 8,
    temps = 2000,
    bruit = 0
  },
  {
    profondeur = 12,
    temps = 2000,
    bruit = 0
  },
  {
    profondeur = 64,
    temps = 3000,
    bruit = 0
  }
}
local maintenant
maintenant = function()
  return clock() * 1000
end
local Recherche = {
  MAT = MAT,
  NIVEAUX = NIVEAUX
}
Recherche.__index = Recherche
Recherche.nouveau = function(jeu, opts)
  if opts == nil then
    opts = { }
  end
  local niveau = opts.niveau
  local cfg = NIVEAUX[niveau or 5]
  local r = setmetatable({
    jeu = jeu,
    profondeur_max = opts.profondeur or cfg.profondeur,
    temps = opts.temps or cfg.temps,
    bruit = opts.bruit or (niveau and cfg.bruit or 0),
    rng = opts.rng or math.random,
    horloge = opts.horloge or maintenant,
    tt = { },
    tt_n = 0,
    killers = { },
    histe = { },
    histe_n = 0,
    prec = { },
    noeuds = 0,
    profondeur_atteinte = 0,
    fini = false
  }, Recherche)
  r.co = create(function()
    return r:_iterer()
  end)
  return r
end
Recherche.avancer = function(self, ms)
  if self.fini then
    return true, self.meilleur
  end
  self.debut = self.debut or (self.horloge)()
  self.echeance = self.echeance or (self.debut + self.temps)
  self.fin_tranche = (self.horloge)() + ms
  local ok, err = resume(self.co)
  if not ok then
    error(err)
  end
  self.fini = status(self.co) == "dead"
  if self.fini then
    return true, self.meilleur
  end
  return false
end
Recherche.meilleur_coup = function(jeu, opts)
  local r = Recherche.nouveau(jeu, opts)
  while true do
    local fini, coup = r:avancer(1e9)
    if fini then
      return coup
    end
  end
end
Recherche.verifier = function(self)
  local t = (self.horloge)()
  if self.meilleur ~= nil and t >= self.echeance then
    self.stop = true
  elseif t >= self.fin_tranche then
    return yield()
  end
end
Recherche.scores_nouveau = function(jeu, opts)
  if opts == nil then
    opts = { }
  end
  local prof = opts.profondeur or Recherche.NIVEAUX[opts.niveau or 5].profondeur
  local r = Recherche.nouveau(jeu, {
    profondeur = prof,
    temps = opts.temps or huge,
    bruit = 0,
    horloge = opts.horloge
  })
  r.elaguer = opts.elaguer or false
  r.scores = { }
  r.fini_scores = false
  r.co_scores = create(function()
    return r:_scores_lancer()
  end)
  return r
end
Recherche._scores = function(self)
  local prof = self.profondeur_max
  local _list_0 = self.jeu:coups()
  for _index_0 = 1, #_list_0 do
    local coup = _list_0[_index_0]
    self.noeuds = self.noeuds + 1
    self:verifier()
    if self.stop then
      break
    end
    self.jeu:jouer(coup)
    local s = -self:negamax(prof - 1, -INF, INF, 1)
    self.jeu:annuler()
    if self.stop then
      break
    end
    self.scores[#self.scores + 1] = {
      coup = coup,
      score = s
    }
  end
  return self.scores
end
Recherche._scores_elague = function(self)
  local prof = self.profondeur_max
  local coups = self.jeu:coups()
  local n = #coups
  local res = { }
  local exact = { }
  local ordre = nil
  if prof >= 4 then
    local cles = { }
    for i = 1, n do
      self.noeuds = self.noeuds + 1
      self:verifier()
      if self.stop then
        break
      end
      self.jeu:jouer(coups[i])
      cles[i] = -self:negamax(prof - 3, -INF, INF, 1)
      self.jeu:annuler()
      if self.stop then
        break
      end
    end
    if not (self.stop) then
      do
        local _accum_0 = { }
        local _len_0 = 1
        for i = 1, n do
          _accum_0[_len_0] = i
          _len_0 = _len_0 + 1
        end
        ordre = _accum_0
      end
      sort(ordre, function(a, b)
        return cles[a] > cles[b]
      end)
    end
  end
  ordre = ordre or (function()
    local _accum_0 = { }
    local _len_0 = 1
    for i = 1, n do
      _accum_0[_len_0] = i
      _len_0 = _len_0 + 1
    end
    return _accum_0
  end)()
  for _index_0 = 1, #ordre do
    local i = ordre[_index_0]
    self.noeuds = self.noeuds + 1
    self:verifier()
    if self.stop then
      break
    end
    local b1, b2 = -INF, -INF
    for k = 1, n do
      local v = exact[k]
      if v ~= nil then
        if v > b1 then
          b1, b2 = v, b1
        elseif v > b2 then
          b2 = v
        end
      end
    end
    local coup = coups[i]
    self.jeu:jouer(coup)
    local s = -self:negamax(prof - 1, -INF, -b2, 1)
    if s == b1 and b1 > -INF then
      s = -self:negamax(prof - 1, -INF, INF, 1)
    end
    self.jeu:annuler()
    if self.stop then
      break
    end
    if s > b2 then
      exact[i] = s
      res[i] = {
        coup = coup,
        score = s
      }
    else
      res[i] = {
        coup = coup,
        score = s,
        borne = true
      }
    end
  end
  for i = 1, n do
    if res[i] then
      self.scores[#self.scores + 1] = res[i]
    end
  end
  return self.scores
end
Recherche._scores_lancer = function(self)
  if self.elaguer then
    return self:_scores_elague()
  else
    return self:_scores()
  end
end
Recherche.avancer_scores = function(self, ms)
  if self.fini_scores then
    return true, self.scores
  end
  self.debut = self.debut or (self.horloge)()
  self.echeance = self.echeance or (self.debut + self.temps)
  self.fin_tranche = (self.horloge)() + ms
  local ok, err = resume(self.co_scores)
  if not ok then
    error(err)
  end
  self.fini_scores = status(self.co_scores) == "dead"
  if self.fini_scores then
    return true, self.scores
  end
  return false
end
Recherche.scores_racine = function(jeu, opts)
  local r = Recherche.scores_nouveau(jeu, opts)
  while true do
    local fini, scores = r:avancer_scores(1e9)
    if fini then
      return scores
    end
  end
end
Recherche.ordonner = function(self, coups, coup_tt, ply)
  local sans_ordre = not self.jeu.ordre
  local ks = self.killers[ply or 1]
  if not (coup_tt ~= nil or sans_ordre or ks) then
    return 
  end
  local cles = { }
  for _index_0 = 1, #coups do
    local c = coups[_index_0]
    local v = 0
    if c == coup_tt then
      v = huge
    elseif ks then
      if ks[1] ~= nil and c == ks[1] then
        v = huge - 1
      end
      if v == 0 and ks[2] ~= nil and c == ks[2] then
        v = huge - 2
      end
    end
    if v < huge - 1 then
      if sans_ordre then
        if v == 0 then
          v = (self.histe[c] or 0)
        end
      else
        if v == 0 then
          v = self.jeu:ordre(c)
        end
      end
    end
    cles[c] = v
  end
  return sort(coups, function(a, b)
    return cles[a] > cles[b]
  end)
end
Recherche._iterer = function(self)
  local coups = self.jeu:coups()
  if #coups == 0 then
    return 
  end
  for prof = 1, self.profondeur_max do
    if prof > 1 then
      sort(coups, function(a, b)
        return (self.prec[a] or -INF) > (self.prec[b] or -INF)
      end)
    end
    local coup = nil
    local score = nil
    if self.bruit == 0 and prof >= 3 and self.score ~= nil then
      local delta = 30
      local alpha_a, beta_a = self.score - delta, self.score + delta
      while true do
        local code
        coup, score, code = self:racine(prof, coups, alpha_a, beta_a)
        if self.stop or coup == nil then
          break
        end
        if code == 0 then
          break
        end
        if code > 0 then
          beta_a = INF
        else
          alpha_a = -INF
        end
      end
    else
      coup, score = self:racine(prof, coups)
    end
    if self.stop or coup == nil then
      break
    end
    self.meilleur, self.score, self.profondeur_atteinte = coup, score, prof
    if abs(score) > MAT - 1000 then
      break
    end
  end
end
Recherche.racine = function(self, prof, coups, alpha, beta)
  alpha = alpha or -INF
  beta = beta or INF
  local alpha0 = alpha
  local haut = false
  local meilleur, meilleur_s = nil, -INF
  local pvs = self.bruit == 0
  local premier = true
  for _index_0 = 1, #coups do
    local coup = coups[_index_0]
    local s = nil
    self.jeu:jouer(coup)
    if pvs and not premier then
      s = -self:negamax(prof - 1, -alpha - 1, -alpha, 1)
      if s > alpha and s < beta then
        s = -self:negamax(prof - 1, -beta, -alpha, 1)
      end
    else
      s = -self:negamax(prof - 1, -beta, -alpha, 1)
    end
    premier = false
    self.jeu:annuler()
    if self.stop then
      return nil
    end
    self.prec[coup] = s
    if self.bruit > 0 then
      s = s + (self.rng)(-self.bruit, self.bruit)
    end
    if s > meilleur_s then
      meilleur, meilleur_s = coup, s
    end
    if self.bruit == 0 and s > alpha then
      alpha = s
      if alpha >= beta then
        haut = true
        break
      end
    end
  end
  if self.stop then
    return nil
  end
  local code = 0
  if self.bruit == 0 then
    if haut then
      code = 1
    end
    if not haut and meilleur_s <= alpha0 then
      code = -1
    end
  end
  return meilleur, meilleur_s, code
end
Recherche.negamax = function(self, prof, alpha, beta, ply)
  self.noeuds = self.noeuds + 1
  if self.noeuds % 256 == 0 then
    self:verifier()
  end
  if self.stop then
    return 0
  end
  do
    local f = self.jeu:fin()
    if f then
      if f > 0 then
        return f - ply
      elseif f < 0 then
        return f + ply
      else
        return 0
      end
    end
  end
  if prof <= 0 and not (self.jeu.calme or self.jeu.coups_tactiques) then
    return self.jeu:evaluer()
  end
  if prof <= 0 then
    return self:quiescence(alpha, beta, ply, 0)
  end
  local h1, h2 = self.jeu:hachage()
  local e = self.tt[h1]
  local coup_tt = nil
  if e and e.h2 == h2 then
    coup_tt = e.coup
    if e.prof >= prof then
      if e.drap == 0 then
        return e.score
      elseif e.drap == 1 then
        alpha = max(alpha, e.score)
      else
        beta = min(beta, e.score)
      end
      if alpha >= beta then
        return e.score
      end
    end
  end
  local coups = self.jeu:coups()
  if #coups == 0 then
    return self.jeu:evaluer()
  end
  self:ordonner(coups, coup_tt, ply)
  local alpha0 = alpha
  local meilleur_s, meilleur_c = -INF, nil
  local premier = true
  for _index_0 = 1, #coups do
    local coup = coups[_index_0]
    local s = nil
    self.jeu:jouer(coup)
    if premier then
      s = -self:negamax(prof - 1, -beta, -alpha, ply + 1)
      premier = false
    else
      s = -self:negamax(prof - 1, -alpha - 1, -alpha, ply + 1)
      if s > alpha and s < beta then
        s = -self:negamax(prof - 1, -beta, -alpha, ply + 1)
      end
    end
    self.jeu:annuler()
    if self.stop then
      return 0
    end
    if s > meilleur_s then
      meilleur_s, meilleur_c = s, coup
    end
    if s > alpha then
      alpha = s
    end
    if alpha >= beta then
      local ks = self.killers[ply]
      if not (ks) then
        ks = { }
        self.killers[ply] = ks
      end
      if ks[1] ~= coup then
        ks[2] = ks[1]
        ks[1] = coup
      end
      if not (self.jeu.ordre) then
        if self.histe_n > 50000 then
          self.histe, self.histe_n = { }, 0
        end
        local old = self.histe[coup] or 0
        self.histe[coup] = old + prof * prof
        if old == 0 then
          self.histe_n = self.histe_n + 1
        end
      end
      break
    end
  end
  local drap = (meilleur_s <= alpha0 and 2) or (meilleur_s >= beta and 1) or 0
  e = self.tt[h1]
  if e == nil then
    if self.tt_n >= TT_MAX then
      local n = 0
      for k in pairs(self.tt) do
        self.tt[k] = nil
        n = n + 1
        if n >= TT_MAX / 8 then
          break
        end
      end
      self.tt_n = self.tt_n - n
    end
    self.tt_n = self.tt_n + 1
    self.tt[h1] = {
      h2 = h2,
      prof = prof,
      drap = drap,
      score = meilleur_s,
      coup = meilleur_c
    }
  elseif prof >= e.prof then
    self.tt[h1] = {
      h2 = h2,
      prof = prof,
      drap = drap,
      score = meilleur_s,
      coup = meilleur_c
    }
  end
  return meilleur_s
end
Recherche.quiescence = function(self, alpha, beta, ply, qply)
  self.noeuds = self.noeuds + 1
  if self.noeuds % 256 == 0 then
    self:verifier()
  end
  if self.stop then
    return 0
  end
  do
    local f = self.jeu:fin()
    if f then
      if f > 0 then
        return f - ply
      elseif f < 0 then
        return f + ply
      else
        return 0
      end
    end
  end
  local stand = self.jeu:evaluer()
  if self.jeu.calme and self.jeu:calme() then
    return stand
  end
  local coups = self.jeu.coups_tactiques and self.jeu:coups_tactiques() or nil
  if coups == nil and self.jeu.calme then
    coups = self.jeu:coups()
  end
  if coups == nil or #coups == 0 then
    return stand
  end
  if stand >= beta or qply >= QMAX then
    return stand
  end
  if stand > alpha then
    alpha = stand
  end
  self:ordonner(coups, nil, ply)
  local meilleur = stand
  for _index_0 = 1, #coups do
    local coup = coups[_index_0]
    self.jeu:jouer(coup)
    local s = -self:quiescence(-beta, -alpha, ply + 1, qply + 1)
    self.jeu:annuler()
    if self.stop then
      return 0
    end
    if s > meilleur then
      meilleur = s
      if s > alpha then
        alpha = s
      end
      if alpha >= beta then
        break
      end
    end
  end
  return meilleur
end
return Recherche
