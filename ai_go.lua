local abs, floor, log, sqrt
do
  local _obj_0 = math
  abs, floor, log, sqrt = _obj_0.abs, _obj_0.floor, _obj_0.log, _obj_0.sqrt
end
local char
char = string.char
local clock
clock = os.clock
local concat, remove
do
  local _obj_0 = table
  concat, remove = _obj_0.concat, _obj_0.remove
end
local KOMI = 7.5
local C_EXPL = 0.7
local W_PRISE, W_SAUV = 6, 3
local TEMPS = {
  300,
  500,
  800,
  1200,
  2000,
  3000,
  4500,
  6000,
  8000,
  10000
}
local NIVEAUX = { }
for i, t in ipairs(TEMPS) do
  NIVEAUX[i] = {
    temps = t
  }
end
local maintenant
maintenant = function()
  return clock() * 1000
end
local aleatoire
aleatoire = function(graine)
  local s
  if graine then
    s = floor(graine) % 2147483646 + 1
  else
    s = 20261015
  end
  return function()
    s = (s * 16807) % 2147483647
    return s
  end
end
local GEOM = { }
local geometrie
geometrie = function(taille)
  local g = GEOM[taille]
  if g then
    return g
  end
  local vois, diag, prio, proche = { }, { }, { }, { }
  for y = 1, taille do
    for x = 1, taille do
      local i = (y - 1) * taille + x
      local v, d = { }, { }
      for nx = x - 1, x + 1 do
        for ny = y - 1, y + 1 do
          local _continue_0 = false
          repeat
            if nx < 1 or nx > taille or ny < 1 or ny > taille then
              _continue_0 = true
              break
            end
            if nx == x and ny == y then
              _continue_0 = true
              break
            else
              if nx == x or ny == y then
                v[#v + 1] = (ny - 1) * taille + nx
              else
                d[#d + 1] = (ny - 1) * taille + nx
              end
            end
            _continue_0 = true
          until true
          if not _continue_0 then
            break
          end
        end
      end
      vois[i], diag[i] = v, d
      prio[i] = abs(x - (taille + 1) / 2) + abs(y - (taille + 1) / 2)
    end
  end
  for y = 1, taille do
    for x = 1, taille do
      local i = (y - 1) * taille + x
      local l = { }
      for dy = -2, 2 do
        for dx = -2, 2 do
          local _continue_0 = false
          repeat
            local nx, ny = x + dx, y + dy
            if abs(dx) + abs(dy) > 2 then
              _continue_0 = true
              break
            end
            if nx < 1 or nx > taille or ny < 1 or ny > taille then
              _continue_0 = true
              break
            end
            l[#l + 1] = (ny - 1) * taille + nx
            _continue_0 = true
          until true
          if not _continue_0 then
            break
          end
        end
      end
      proche[i] = l
    end
  end
  local tous = { }
  for i = 1, taille * taille do
    tous[i] = i
  end
  local demi = floor((taille + 1) / 2)
  local centre = (demi - 1) * taille + demi
  g = {
    taille = taille,
    n = taille * taille,
    vois = vois,
    diag = diag,
    prio = prio,
    proche = proche,
    tous = tous,
    centre = centre
  }
  GEOM[taille] = g
  return g
end
local etiquette = 0
local MARQ = { }
local LIBMARQ = { }
local PILE = { }
local MEMBRES = { }
local CAP = { }
local C1, C2, C3 = { }, { }, { }
local CU, CC, COFF = { }, { }, { }
local CAPS = { }
local prof, ncaps = 0, 0
local CHEMIN = { }
local nchemin = 0
local groupe
groupe = function(P, i, vois)
  local couleur = P[i]
  etiquette = etiquette + 1
  local m = etiquette
  local nlib, n, np = 0, 0, 1
  PILE[1] = i
  MARQ[i], LIBMARQ[i] = m, m
  while np > 0 do
    local c = PILE[np]
    np = np - 1
    MEMBRES[n + 1] = c
    n = n + 1
    local _list_0 = vois[c]
    for _index_0 = 1, #_list_0 do
      local v = _list_0[_index_0]
      if P[v] == 0 then
        if LIBMARQ[v] ~= m then
          LIBMARQ[v] = m
          nlib = nlib + 1
          if nlib > 1 then
            return 2, n
          end
        end
      elseif P[v] == couleur and MARQ[v] ~= m then
        MARQ[v] = m
        np = np + 1
        PILE[np] = v
      end
    end
  end
  return nlib, n
end
local en_atari
en_atari = function(P, i, vois)
  local couleur = P[i]
  etiquette = etiquette + 1
  local m = etiquette
  local np = 1
  PILE[1] = i
  MARQ[i], LIBMARQ[i] = m, m
  local nlib = 0
  while np > 0 do
    local c = PILE[np]
    np = np - 1
    local _list_0 = vois[c]
    for _index_0 = 1, #_list_0 do
      local v = _list_0[_index_0]
      if P[v] == 0 then
        if LIBMARQ[v] ~= m then
          LIBMARQ[v] = m
          nlib = nlib + 1
          if nlib > 1 then
            return false
          end
        end
      elseif P[v] == couleur and MARQ[v] ~= m then
        MARQ[v] = m
        np = np + 1
        PILE[np] = v
      end
    end
  end
  return true
end
local jouer
jouer = function(P, i, c, vois)
  local adverse = 3 - c
  P[i] = c
  local ncap = 0
  local _list_0 = vois[i]
  for _index_0 = 1, #_list_0 do
    local _continue_0 = false
    repeat
      local v = _list_0[_index_0]
      if P[v] == adverse then
        local libres = 0
        local _list_1 = vois[v]
        for _index_1 = 1, #_list_1 do
          local w = _list_1[_index_1]
          if P[w] == 0 then
            libres = libres + 1
            if libres == 2 then
              break
            end
          end
        end
        if libres == 2 then
          _continue_0 = true
          break
        end
        local nlib, n = groupe(P, v, vois)
        if nlib == 0 then
          for k = 1, n do
            CAP[ncap + 1] = MEMBRES[k]
            ncap = ncap + 1
            P[MEMBRES[k]] = 0
          end
        end
      end
      _continue_0 = true
    until true
    if not _continue_0 then
      break
    end
  end
  local _list_1 = vois[i]
  for _index_0 = 1, #_list_1 do
    local w = _list_1[_index_0]
    if P[w] == 0 then
      return true, ncap
    end
  end
  if (groupe(P, i, vois)) == 0 then
    P[i] = 0
    return false
  end
  return true, ncap
end
local annuler_coup
annuler_coup = function(P, i, c, ncap)
  P[i] = 0
  local adverse = 3 - c
  for k = 1, ncap do
    P[CAP[k]] = adverse
  end
end
local est_oeil
est_oeil = function(P, i, c, vois, diag)
  local _list_0 = vois[i]
  for _index_0 = 1, #_list_0 do
    local v = _list_0[_index_0]
    if not (P[v] == c) then
      return false
    end
  end
  local d = diag[i]
  local nd = #d
  local req
  if nd == 4 then
    req = 3
  else
    req = nd
  end
  local n = 0
  for _index_0 = 1, #d do
    local v = d[_index_0]
    if P[v] == c then
      n = n + 1
    end
  end
  return n >= req
end
local entoure
entoure = function(P, i, c, vois)
  local _list_0 = vois[i]
  for _index_0 = 1, #_list_0 do
    local v = _list_0[_index_0]
    if not (P[v] == c) then
      return false
    end
  end
  return true
end
local contre_adverse
contre_adverse = function(P, i, c, vois)
  local _list_0 = vois[i]
  for _index_0 = 1, #_list_0 do
    local v = _list_0[_index_0]
    if P[v] == 3 - c then
      return true
    end
  end
  return false
end
local cle
cle = function(P, taille)
  local lignes = { }
  for y = 1, taille do
    local d = y - 1
    local ligne = { }
    for x = 1, taille do
      ligne[x] = char(48 + P[d * taille + x])
    end
    lignes[y] = concat(ligne)
  end
  return concat(lignes, "/")
end
local empiler
empiler = function(i, c, ncap)
  prof = prof + 1
  CU[prof] = i
  CC[prof] = c
  COFF[prof] = ncaps
  for k = 1, ncap do
    ncaps = ncaps + 1
    CAPS[ncaps] = CAP[k]
  end
end
local depiler
depiler = function(P, cible)
  while prof > cible do
    local i, c = CU[prof], CC[prof]
    P[i] = 0
    local adverse = 3 - c
    for k = COFF[prof] + 1, ncaps do
      P[CAPS[k]] = adverse
    end
    ncaps = COFF[prof]
    prof = prof - 1
  end
end
local trier
trier = function(liste, g)
  for i = 2, #liste do
    local v = liste[i]
    local pv = g.prio[v]
    local k = i - 1
    while k >= 1 and (g.prio[liste[k]] > pv or (g.prio[liste[k]] == pv and liste[k] > v)) do
      liste[k + 1] = liste[k]
      k = k - 1
    end
    liste[k + 1] = v
  end
  return liste
end
local coups_legaux
coups_legaux = function(P, c, g, vues, avec_superko)
  local liste, nl = { }, 0
  for i = 1, g.n do
    local _continue_0 = false
    repeat
      if not (P[i] == 0) then
        _continue_0 = true
        break
      end
      local ok, ncap = jouer(P, i, c, g.vois)
      if ok then
        if not avec_superko or not (vues and vues[cle(P, g.taille)]) then
          nl = nl + 1
          liste[nl] = i
        end
        annuler_coup(P, i, c, ncap)
      end
      _continue_0 = true
    until true
    if not _continue_0 then
      break
    end
  end
  return trier(liste, g)
end
local score_surface
score_surface = function(P, g, komi)
  local points = {
    0,
    0,
    0
  }
  for i = 1, g.n do
    local c = P[i]
    if c == 1 or c == 2 then
      local _update_0 = c
      points[_update_0] = points[_update_0] + 1
    end
  end
  etiquette = etiquette + 1
  local m = etiquette
  for i = 1, g.n do
    local _continue_0 = false
    repeat
      if not (P[i] == 0) then
        _continue_0 = true
        break
      end
      if LIBMARQ[i] == m then
        _continue_0 = true
        break
      end
      local np = 1
      PILE[1] = i
      LIBMARQ[i] = m
      local b1, b2, nr = false, false, 0
      while np > 0 do
        local cur = PILE[np]
        np = np - 1
        nr = nr + 1
        local _list_0 = g.vois[cur]
        for _index_0 = 1, #_list_0 do
          local v = _list_0[_index_0]
          local cv = P[v]
          if cv == 0 then
            if not (LIBMARQ[v] == m) then
              LIBMARQ[v] = m
              np = np + 1
              PILE[np] = v
            end
          else
            if cv == 1 then
              b1 = true
            else
              b2 = true
            end
          end
        end
      end
      if b1 and not b2 then
        local _update_0 = 1
        points[_update_0] = points[_update_0] + nr
      else
        if b2 and not b1 then
          local _update_0 = 2
          points[_update_0] = points[_update_0] + nr
        end
      end
      _continue_0 = true
    until true
    if not _continue_0 then
      break
    end
  end
  return points[1] - (points[2] + komi)
end
local Position = { }
Position.__index = Position
Position.vers_xy = function(self, coup)
  if coup == 0 then
    return nil
  end
  local i = coup - 1
  return i % self.taille + 1, floor(i / self.taille) + 1
end
Position.index = function(self, x, y)
  return (y - 1) * self.taille + x
end
Position.coups = function(self)
  local liste = coups_legaux(self.p, self.joueur, self.g, self.vues, true)
  liste[#liste + 1] = 0
  return liste
end
local NOEUDS_MAX = 200000
local AiGo = {
  KOMI = KOMI,
  NIVEAUX = NIVEAUX,
  NOEUDS_MAX = NOEUDS_MAX
}
AiGo.nouveau = function(opts)
  if opts == nil then
    opts = { }
  end
  local taille = opts.taille or 9
  local g = geometrie(taille)
  local p = { }
  local plateau = opts.plateau or { }
  for y = 1, taille do
    local ligne = plateau[y]
    for x = 1, taille do
      p[(y - 1) * taille + x] = (ligne and ligne[x]) or 0
    end
  end
  local vues = { }
  for k in pairs(opts.vues or { }) do
    vues[k] = true
  end
  local komi
  if opts.komi == nil then
    komi = KOMI
  else
    komi = opts.komi
  end
  return setmetatable({
    taille = taille,
    g = g,
    p = p,
    joueur = opts.joueur or 1,
    vues = vues,
    komi = komi,
    graine = opts.graine,
    adversaire_a_passe = opts.adversaire_a_passe and true or false
  }, Position)
end
AiGo.depuis_jeu = function(jeu)
  return AiGo.nouveau({
    taille = jeu.taille,
    plateau = jeu.plateau,
    joueur = jeu.joueur,
    vues = jeu.vues
  })
end
local Moteur = { }
Moteur.__index = Moteur
local NV, VW, FILS, CCOUP = { }, { }, { }, { }
local dernier = 0
local collecter
collecter = function(P, c, g, m, liste, tabou)
  local vois, diag = g.vois, g.diag
  local nc1, nc2, nc3 = 0, 0, 0
  for _index_0 = 1, #liste do
    local _continue_0 = false
    repeat
      local i = liste[_index_0]
      if not (P[i] == 0) then
        _continue_0 = true
        break
      end
      if i == tabou then
        _continue_0 = true
        break
      end
      if est_oeil(P, i, c, vois, diag) then
        _continue_0 = true
        break
      end
      if entoure(P, i, c, vois) then
        _continue_0 = true
        break
      end
      local prio = 1
      local _list_0 = vois[i]
      for _index_1 = 1, #_list_0 do
        local _continue_1 = false
        repeat
          local v = _list_0[_index_1]
          local pv = P[v]
          if pv == 0 then
            _continue_1 = true
            break
          end
          local libres = 0
          local _list_1 = vois[v]
          for _index_2 = 1, #_list_1 do
            local w = _list_1[_index_2]
            if P[w] == 0 then
              libres = libres + 1
              if libres == 2 then
                break
              end
            end
          end
          if libres == 2 then
            _continue_1 = true
            break
          end
          if not (en_atari(P, v, vois)) then
            _continue_1 = true
            break
          end
          if pv == c and prio < 2 then
            prio = W_SAUV
          end
          if pv ~= c then
            prio = 3
          end
          _continue_1 = true
        until true
        if not _continue_1 then
          break
        end
      end
      if prio == 3 then
        nc3 = nc3 + 1
        C3[nc3] = i
      else
        if prio == 2 then
          nc2 = nc2 + 1
          C2[nc2] = i
        else
          if contre_adverse(P, i, c, vois) then
            _continue_0 = true
            break
          end
          nc1 = nc1 + 1
          C1[nc1] = i
        end
      end
      _continue_0 = true
    until true
    if not _continue_0 then
      break
    end
  end
  return nc1, nc2, nc3
end
local playout
playout = function(P, c, g, rnd, maxcoups, ref)
  local tabou = 0
  local passes = 0
  for tour = 1, maxcoups do
    local _continue_0 = false
    repeat
      etiquette = etiquette + 1
      local m = etiquette
      local ouverture = tour <= 4
      local liste
      if ouverture then
        liste = g.tous
      else
        liste = g.proche[ref]
      end
      local nc1, nc2, nc3 = collecter(P, c, g, m, liste, tabou)
      if nc1 + nc2 + nc3 == 0 and not ouverture then
        etiquette = etiquette + 1
        nc1, nc2, nc3 = collecter(P, c, g, m, g.tous, tabou)
      end
      local total = nc1 + nc2 + nc3
      if total == 0 or (not ouverture and rnd() % 64 == 0) then
        passes = passes + 1
        if passes >= 2 then
          break
        end
        c = 3 - c
        _continue_0 = true
        break
      end
      passes = 0
      local w1, w2 = W_PRISE * nc3, W_SAUV * nc2
      local r = rnd() % (w1 + w2 + nc1)
      local i
      if r < w1 then
        i = C3[floor(r / W_PRISE) + 1]
      else
        if r < w1 + w2 then
          i = C2[floor((r - w1) / W_SAUV) + 1]
        else
          i = C1[r - w1 - w2 + 1]
        end
      end
      local ok, ncap = jouer(P, i, c, g.vois)
      if not (ok) then
        _continue_0 = true
        break
      end
      empiler(i, c, ncap)
      ref = i
      tabou = i
      c = 3 - c
      _continue_0 = true
    until true
    if not _continue_0 then
      break
    end
  end
end
local a_tactique
a_tactique = function(P, c, g)
  local vois = g.vois
  for i = 1, g.n do
    local _continue_0 = false
    repeat
      if not (P[i] == 0) then
        _continue_0 = true
        break
      end
      if est_oeil(P, i, c, vois, g.diag) then
        _continue_0 = true
        break
      end
      if entoure(P, i, c, vois) then
        _continue_0 = true
        break
      end
      local _list_0 = vois[i]
      for _index_0 = 1, #_list_0 do
        local _continue_1 = false
        repeat
          local v = _list_0[_index_0]
          local pv = P[v]
          if pv == 0 then
            _continue_1 = true
            break
          end
          if en_atari(P, v, vois) then
            return true
          end
          _continue_1 = true
        until true
        if not _continue_1 then
          break
        end
      end
      _continue_0 = true
    until true
    if not _continue_0 then
      break
    end
  end
  return false
end
local liberer_arbre
liberer_arbre = function()
  for k = 1, dernier do
    NV[k], VW[k], FILS[k], CCOUP[k] = nil, nil, nil, nil
  end
  dernier = 0
end
AiGo.moteur = function(position, niveau, horloge)
  local itmax, noeuds_max = nil, nil
  horloge = horloge or maintenant
  if type(horloge) == "table" then
    itmax = horloge.iterations_max
    noeuds_max = horloge.noeuds_max
    horloge = horloge.horloge or maintenant
  end
  noeuds_max = noeuds_max or NOEUDS_MAX
  local n = niveau or 5
  if n > 10 then
    n = 10
  end
  if n < 1 then
    n = 1
  end
  local cfg = NIVEAUX[n]
  local g = position.g
  liberer_arbre()
  local m = setmetatable({
    temps = cfg.temps,
    niveau = n,
    stop = false,
    fini = false,
    horloge = horloge,
    iterations_max = itmax,
    noeuds_max = noeuds_max,
    noeuds = 0,
    iterations = 0,
    position = position,
    p = position.p,
    joueur = position.joueur,
    komi = position.komi,
    g = g,
    rnd = aleatoire(position.graine)
  }, Moteur)
  m:demarrer()
  return m
end
Moteur.nouveau_noeud = function(soi, coup)
  dernier = dernier + 1
  NV[dernier] = 0
  VW[dernier] = 0
  CCOUP[dernier] = coup
  FILS[dernier] = nil
  soi.noeuds = dernier
  return dernier
end
local contient
contient = function(liste, v)
  for _index_0 = 1, #liste do
    local x = liste[_index_0]
    if x == v then
      return true
    end
  end
  return false
end
Moteur.demarrer = function(self)
  self.coups = coups_legaux(self.p, self.joueur, self.g, self.position.vues, true)
  self.interdits = { }
  local _list_0 = coups_legaux(self.p, self.joueur, self.g, nil, false)
  for _index_0 = 1, #_list_0 do
    local i = _list_0[_index_0]
    if not (contient(self.coups, i)) then
      self.interdits[i] = true
    end
  end
  if #self.coups > 0 then
    self.meilleur = self.coups[1]
  else
    self.meilleur = 0
  end
  if #self.coups == 0 or self:doit_passer() then
    self.meilleur = 0
    self.fini = true
    return 
  end
  self.racine = self:nouveau_noeud(0)
end
Moteur.doit_passer = function(self)
  local P, g = self.p, self.g
  local d = score_surface(P, g, self.komi)
  local ecart
  if self.joueur == 1 then
    ecart = d
  else
    ecart = -d
  end
  if not (ecart > 0) then
    return false
  end
  if a_tactique(P, self.joueur, g) then
    return false
  end
  if self.position.adversaire_a_passe then
    return true
  end
  local _list_0 = self.coups
  for _index_0 = 1, #_list_0 do
    local i = _list_0[_index_0]
    if not (est_oeil(P, i, self.joueur, g.vois, g.diag)) then
      return false
    end
  end
  return true
end
Moteur.developper = function(self, noeud, ply)
  if dernier >= self.noeuds_max then
    return 
  end
  local c
  if ply == 0 then
    c = self.joueur
  else
    c = 3 - self.joueur
  end
  local fils = { }
  local _list_0 = coups_legaux(self.p, c, self.g, nil, false)
  for _index_0 = 1, #_list_0 do
    local _continue_0 = false
    repeat
      local i = _list_0[_index_0]
      if self.interdits[i] then
        _continue_0 = true
        break
      end
      fils[#fils + 1] = self:nouveau_noeud(i)
      if dernier >= self.noeuds_max then
        break
      end
      _continue_0 = true
    until true
    if not _continue_0 then
      break
    end
  end
  FILS[noeud] = fils
end
Moteur.choisir = function(self, noeud, ply)
  local fils = FILS[noeud]
  if not (fils and #fils > 0) then
    return nil
  end
  local signe
  if ply % 2 == 0 then
    signe = 1
  else
    signe = -1
  end
  local base = log(NV[noeud] + 1)
  local meilleur, ms = nil, -1e18
  for _index_0 = 1, #fils do
    local f = fils[_index_0]
    local nv = NV[f]
    local s
    if nv == 0 then
      s = 1e9
    else
      s = (VW[f] / nv) * signe + C_EXPL * sqrt(base / nv)
    end
    if s >= ms then
      meilleur, ms = f, s
    end
  end
  return meilleur
end
Moteur.iteration = function(self)
  local P, g = self.p, self.g
  self.iterations = self.iterations + 1
  local base_prof = prof
  nchemin = 1
  CHEMIN[1] = self.racine
  local noeud = self.racine
  local ply = 0
  local ref = g.centre
  while NV[noeud] > 0 do
    local f = self:choisir(noeud, ply)
    if not (f) then
      break
    end
    local i = CCOUP[f]
    local c
    if ply % 2 == 0 then
      c = self.joueur
    else
      c = 3 - self.joueur
    end
    local ok, ncap = jouer(P, i, c, g.vois)
    if not (ok) then
      break
    end
    empiler(i, c, ncap)
    ref = i
    ply = ply + 1
    noeud = f
    nchemin = nchemin + 1
    CHEMIN[nchemin] = f
  end
  if not (FILS[noeud]) then
    self:developper(noeud, ply)
  end
  local c
  if ply % 2 == 0 then
    c = self.joueur
  else
    c = 3 - self.joueur
  end
  playout(P, c, g, self.rnd, g.n * 2, ref)
  local v = score_surface(P, g, self.komi)
  depiler(P, base_prof)
  if self.joueur == 1 then
    v = v
  else
    v = -v
  end
  v = v / g.n
  for k = 1, nchemin do
    local _update_0 = CHEMIN[k]
    NV[_update_0] = NV[_update_0] + 1
    local _update_1 = CHEMIN[k]
    VW[_update_1] = VW[_update_1] + v
  end
  return self:meilleur_coup()
end
Moteur.meilleur_coup = function(self)
  local fils = FILS[self.racine]
  if not (fils) then
    return 
  end
  local best, bnv, bs = self.meilleur, -1, -1e18
  for _index_0 = 1, #fils do
    local _continue_0 = false
    repeat
      local f = fils[_index_0]
      local i = CCOUP[f]
      if i == 0 then
        _continue_0 = true
        break
      end
      local nv = NV[f]
      local q
      if nv > 0 then
        q = VW[f] / nv
      else
        q = -1e18
      end
      if nv > bnv or (nv == bnv and q > bs) then
        best, bnv, bs = i, nv, q
      end
      _continue_0 = true
    until true
    if not _continue_0 then
      break
    end
  end
  self.meilleur = best
end
Moteur.classement = function(self)
  local fils = FILS[self.racine]
  if not (fils) then
    return { }
  end
  local liste = { }
  for _index_0 = 1, #fils do
    local f = fils[_index_0]
    local nv = NV[f]
    liste[#liste + 1] = {
      coup = CCOUP[f],
      visites = nv,
      moyenne = (function()
        if nv > 0 then
          return VW[f] / nv * self.g.n
        else
          return nil
        end
      end)()
    }
  end
  return liste
end
Moteur.avancer = function(self, ms)
  if self.fini then
    return true, self.meilleur
  end
  self.debut = self.debut or (self.horloge)()
  self.echeance = self.echeance or (self.debut + self.temps)
  local limite = (self.horloge)() + (ms or 1e9)
  while true do
    if self.stop then
      break
    end
    if self.iterations_max then
      if self.iterations >= self.iterations_max then
        break
      end
    else
      if self.iterations % 16 == 0 and (self.horloge)() >= self.echeance then
        break
      end
    end
    if self.iterations % 16 == 0 and (self.horloge)() >= limite then
      break
    end
    self:iteration()
  end
  local fini = self.stop
  if not fini and self.iterations_max then
    fini = self.iterations >= self.iterations_max
  end
  if not fini and not self.iterations_max then
    fini = (self.horloge)() >= self.echeance
  end
  if fini then
    self.fini = true
    return true, self.meilleur
  end
  return false
end
local _scrap_0 = AiGo
local SEUIL_MORT = 0.7
local MORTES_PAR_DEFAUT = 40
local copier_plateau
copier_plateau = function(P, n)
  local C = { }
  for i = 1, n do
    C[i] = P[i]
  end
  return C
end
local groupe_entier
groupe_entier = function(P, g, i, vus)
  local couleur = P[i]
  local pile = {
    i
  }
  vus[i] = true
  local cases = { }
  while #pile > 0 do
    local c = remove(pile)
    cases[#cases + 1] = c
    local _list_0 = g.vois[c]
    for _index_0 = 1, #_list_0 do
      local v = _list_0[_index_0]
      if P[v] == couleur and not vus[v] then
        vus[v] = true
        pile[#pile + 1] = v
      end
    end
  end
  return cases
end
Moteur.mortes = function(position, nb_playouts)
  local P, g = position.p, position.g
  if not (P and g) then
    return { }
  end
  local nb = nb_playouts or MORTES_PAR_DEFAUT
  if nb < 1 then
    nb = 1
  end
  local vus = { }
  local groupes = { }
  for i = 1, g.n do
    local _continue_0 = false
    repeat
      if P[i] == 0 or vus[i] then
        _continue_0 = true
        break
      end
      groupes[#groupes + 1] = groupe_entier(P, g, i, vus)
      _continue_0 = true
    until true
    if not _continue_0 then
      break
    end
  end
  if #groupes == 0 then
    return { }
  end
  local perdus = { }
  for k = 1, #groupes do
    perdus[k] = 0
  end
  for t = 1, nb do
    local C = copier_plateau(P, g.n)
    local rnd = aleatoire((function()
      if position.graine then
        return position.graine + t
      else
        return nil
      end
    end)())
    playout(C, position.joueur, g, rnd, g.n * 2, g.centre)
    for k = 1, #groupes do
      local n = 0
      local _list_0 = groupes[k]
      for _index_0 = 1, #_list_0 do
        local c = _list_0[_index_0]
        if C[c] ~= P[c] then
          n = n + 1
        end
      end
      local _update_0 = k
      perdus[_update_0] = perdus[_update_0] + n
    end
  end
  local morts = { }
  for k = 1, #groupes do
    local _continue_0 = false
    repeat
      if perdus[k] <= SEUIL_MORT * nb * #groupes[k] then
        _continue_0 = true
        break
      end
      local _list_0 = groupes[k]
      for _index_0 = 1, #_list_0 do
        local c = _list_0[_index_0]
        local x = c % g.taille
        if x == 0 then
          x = g.taille
        else
          local _scrap_1 = x
        end
        morts[#morts + 1] = {
          x,
          floor((c - 1) / g.taille) + 1
        }
      end
      _continue_0 = true
    until true
    if not _continue_0 then
      break
    end
  end
  return morts
end
AiGo.mortes = Moteur.mortes
AiGo.SEUIL_MORT = SEUIL_MORT
AiGo.MORTES_PAR_DEFAUT = MORTES_PAR_DEFAUT
AiGo.marge = function(position)
  if not (position and position.p and position.g) then
    return nil
  end
  return score_surface(position.p, position.g, position.komi or KOMI)
end
return AiGo
