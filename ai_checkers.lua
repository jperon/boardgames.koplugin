local band, bor, bxor, bnot, lshift, rshift
do
  local _obj_0 = require("bit")
  band, bor, bxor, bnot, lshift, rshift = _obj_0.band, _obj_0.bor, _obj_0.bxor, _obj_0.bnot, _obj_0.lshift, _obj_0.rshift
end
local Zobrist = require("zobrist")
local AiCheckers10 = require("ai_checkers_10")
local MAT = 1000000
local step_UL
step_UL = function(b)
  return bor(rshift(band(b, 0x0F0F0F00), 4), rshift(band(b, 0xE0E0E0E0), 5))
end
local step_UR
step_UR = function(b)
  return bor(rshift(band(b, 0x07070700), 3), rshift(band(b, 0xF0F0F0F0), 4))
end
local step_DL
step_DL = function(b)
  return bor(lshift(band(b, 0x0F0F0F0F), 4), lshift(band(b, 0x00E0E0E0), 3))
end
local step_DR
step_DR = function(b)
  return bor(lshift(band(b, 0x07070707), 5), lshift(band(b, 0x00F0F0F0), 4))
end
local STEPS = {
  step_UL,
  step_UR,
  step_DL,
  step_DR
}
local DIRS = {
  {
    1,
    2
  },
  {
    3,
    4
  },
  {
    1,
    2,
    3,
    4
  },
  {
    1,
    2,
    3,
    4
  }
}
local POW, XS, YS, BIT_OF = { }, { }, { }, { }
local WPV, BPV, KV = { }, { }, { }
local NB = {
  { },
  { },
  { },
  { }
}
local NB2 = {
  { },
  { },
  { },
  { }
}
local PC16, CTZ16 = { }, { }
local ctz
ctz = function(v)
  local t = band(v, 0xFFFF)
  if t ~= 0 then
    return CTZ16[t]
  else
    return 16 + CTZ16[rshift(v, 16)]
  end
end
local popcount
popcount = function(b)
  return PC16[band(b, 0xFFFF)] + PC16[rshift(b, 16)]
end
local init
init = function()
  PC16[0] = 0
  CTZ16[0] = 0
  for i = 1, 65535 do
    PC16[i] = PC16[rshift(i, 1)] + band(i, 1)
    if band(i, 1) == 1 then
      CTZ16[i] = 0
    else
      CTZ16[i] = CTZ16[rshift(i, 1)] + 1
    end
  end
  for b = 0, 31 do
    POW[b + 1] = lshift(1, b)
    local s = rshift(b, 2)
    local c = band(b, 3)
    local x
    if s % 2 == 0 then
      x = 2 * c + 2
    else
      x = 2 * c + 1
    end
    local y = s + 1
    XS[b + 1] = x
    YS[b + 1] = y
    BIT_OF[8 * s + x] = b
    local centre
    if math.abs(x - 4) <= 1 and math.abs(y - 4) <= 1 then
      centre = 4
    else
      centre = 0
    end
    WPV[b + 1] = 100 + 2 * (8 - y) + centre + ((function()
      if y == 8 then
        return 5
      else
        return 0
      end
    end)())
    BPV[b + 1] = 100 + 2 * (y - 1) + centre + ((function()
      if y == 1 then
        return 5
      else
        return 0
      end
    end)())
    KV[b + 1] = 300 + centre
  end
  for y = 1, 8 do
    for x = 1, 8 do
      if (x + y) % 2 == 0 then
        BIT_OF[8 * (y - 1) + x] = -1
      end
    end
  end
  for d = 1, 4 do
    local fn = STEPS[d]
    local nb, nb2 = NB[d], NB2[d]
    for b = 0, 31 do
      local n1 = fn(POW[b + 1])
      if n1 == 0 then
        nb[b + 1] = -1
        nb2[b + 1] = -1
      else
        local i1 = ctz(n1)
        nb[b + 1] = i1
        local n2 = fn(POW[i1 + 1])
        if n2 == 0 then
          nb2[b + 1] = -1
        else
          nb2[b + 1] = ctz(n2)
        end
      end
    end
  end
end
init()
local cle_cache = { }
local cles
cles = function(n)
  local t = cle_cache[n]
  if not (t) then
    t = {
      pieces = Zobrist.table(n * n, 4),
      trait = Zobrist.table(1, 2)[1]
    }
    cle_cache[n] = t
  end
  return t
end
local poser
poser = function(j, i, code)
  local anc = j.c[i]
  if anc == code then
    return 
  end
  local z = j.Z.pieces[i]
  local p = POW[BIT_OF[i] + 1]
  local m = bnot(p)
  if anc ~= 0 then
    j.h1 = bxor(j.h1, z[anc][1])
    j.h2 = bxor(j.h2, z[anc][2])
    if anc == 1 then
      j.pb = band(j.pb, m)
    elseif anc == 2 then
      j.nb = band(j.nb, m)
    elseif anc == 3 then
      j.db = band(j.db, m)
    else
      j.dn = band(j.dn, m)
    end
  end
  if code ~= 0 then
    j.h1 = bxor(j.h1, z[code][1])
    j.h2 = bxor(j.h2, z[code][2])
    if code == 1 then
      j.pb = bor(j.pb, p)
    elseif code == 2 then
      j.nb = bor(j.nb, p)
    elseif code == 3 then
      j.db = bor(j.db, p)
    else
      j.dn = bor(j.dn, p)
    end
  end
  j.c[i] = code
  j.nm = j.nm + 1
  j.undo[j.mb + 8 + 2 * j.nm] = i
  j.undo[j.mb + 9 + 2 * j.nm] = anc
end
local sauts_comptes
sauts_comptes = function(st, b, code)
  local k = 0
  local _list_0 = DIRS[code]
  for _index_0 = 1, #_list_0 do
    local d = _list_0[_index_0]
    local n1 = NB[d][b + 1]
    if n1 >= 0 and band(st[7], POW[n1 + 1]) ~= 0 and band(st[8], POW[n1 + 1]) == 0 then
      local n2 = NB2[d][b + 1]
      if n2 >= 0 and band(st[5], POW[n2 + 1]) == 0 and band(st[8], POW[n2 + 1]) == 0 then
        k = k + 1
      end
    end
  end
  return k
end
local saut_ieme
saut_ieme = function(st, b, code, i)
  local k = 0
  local _list_0 = DIRS[code]
  for _index_0 = 1, #_list_0 do
    local d = _list_0[_index_0]
    local n1 = NB[d][b + 1]
    if n1 >= 0 and band(st[7], POW[n1 + 1]) ~= 0 and band(st[8], POW[n1 + 1]) == 0 then
      local n2 = NB2[d][b + 1]
      if n2 >= 0 and band(st[5], POW[n2 + 1]) == 0 and band(st[8], POW[n2 + 1]) == 0 then
        k = k + 1
        if k == i then
          return d, n1, n2
        end
      end
    end
  end
  return nil, nil, nil
end
local AiCheckers = { }
AiCheckers.MAT = MAT
AiCheckers.__index = AiCheckers
AiCheckers.nouveau = function(opts)
  local taille = (opts and opts.taille) or 10
  if not (taille == 8) then
    return AiCheckers10.nouveau(opts)
  end
  local j = {
    N = 8,
    recule = false,
    volante = false,
    c = { },
    pb = 0,
    nb = 0,
    db = 0,
    dn = 0,
    trait = 1,
    undo = { },
    sp = 0,
    bstack = { },
    bt = 0,
    mb = 0,
    nm = 0,
    pool = { },
    listes = { },
    cur = 0,
    h1 = 0,
    h2 = 0,
    Z = cles(8),
    st = { },
    chm = { },
    prs = { },
    chm_n = 0,
    debut = 0
  }
  for i = 1, 64 do
    j.c[i] = 0
  end
  for y = 1, 3 do
    for x = 1, 8 do
      if (x + y) % 2 == 1 then
        local i = 8 * (y - 1) + x
        j.c[i] = 2
        j.nb = bor(j.nb, POW[BIT_OF[i] + 1])
      end
    end
  end
  for y = 6, 8 do
    for x = 1, 8 do
      if (x + y) % 2 == 1 then
        local i = 8 * (y - 1) + x
        j.c[i] = 1
        j.pb = bor(j.pb, POW[BIT_OF[i] + 1])
      end
    end
  end
  setmetatable(j, AiCheckers)
  j:recalculer_hachage()
  return j
end
AiCheckers.depuis_jeu = function(eng)
  local n = eng.board_size
  if not (n == 8) then
    return AiCheckers10.depuis_jeu(eng)
  end
  local j = AiCheckers.nouveau({
    taille = 8
  })
  j.pb, j.nb, j.db, j.dn = 0, 0, 0, 0
  for y = 1, n do
    for x = 1, n do
      local p = eng.board[y][x]
      local code = (p and p:type()) or 0
      local i = 8 * (y - 1) + x
      j.c[i] = code
      if code ~= 0 then
        local qb = POW[BIT_OF[i] + 1]
        if code == 1 then
          j.pb = bor(j.pb, qb)
        elseif code == 2 then
          j.nb = bor(j.nb, qb)
        elseif code == 3 then
          j.db = bor(j.db, qb)
        else
          j.dn = bor(j.dn, qb)
        end
      end
    end
  end
  j.trait = eng.turn
  j:recalculer_hachage()
  return j
end
AiCheckers.recalculer_hachage = function(self)
  local z = self.Z
  local h1, h2 = 0, 0
  for i = 1, 64 do
    local code = self.c[i]
    if code ~= 0 then
      h1 = bxor(h1, z.pieces[i][code][1])
      h2 = bxor(h2, z.pieces[i][code][2])
    end
  end
  h1 = bxor(h1, z.trait[self.trait][1])
  h2 = bxor(h2, z.trait[self.trait][2])
  self.h1, self.h2 = h1, h2
end
AiCheckers.jouer = function(self, coup)
  local u = self.undo
  local base = self.sp
  self.bt = self.bt + 1
  self.bstack[self.bt] = base
  u[base + 1] = self.trait
  u[base + 2] = self.h1
  u[base + 3] = self.h2
  u[base + 4] = self.pb
  u[base + 5] = self.nb
  u[base + 6] = self.db
  u[base + 7] = self.dn
  u[base + 8] = self.cur
  self.mb = base
  self.nm = 0
  local x, y = coup.depart[1], coup.depart[2]
  local code = self.c[8 * (y - 1) + x]
  for i, hop in ipairs(coup.chemin) do
    poser(self, 8 * (y - 1) + x, 0)
    local prise = coup.prises[i]
    if prise then
      poser(self, 8 * (prise[2] - 1) + prise[1], 0)
    end
    poser(self, 8 * (hop[2] - 1) + hop[1], code)
    x, y = hop[1], hop[2]
  end
  if code == 1 or code == 2 then
    local rangee = (code == 1) and 1 or self.N
    if y == rangee then
      poser(self, 8 * (y - 1) + x, (code == 1) and 3 or 4)
    end
  end
  u[base + 9] = self.nm
  self.sp = base + 10 + 2 * self.nm
  local ancien = self.trait
  self.trait = 3 - self.trait
  local t = self.Z.trait
  self.h1 = bxor(bxor(self.h1, t[ancien][1]), t[self.trait][1])
  self.h2 = bxor(bxor(self.h2, t[ancien][2]), t[self.trait][2])
end
AiCheckers.annuler = function(self)
  local base = self.bstack[self.bt]
  self.bt = self.bt - 1
  local u = self.undo
  self.trait = u[base + 1]
  self.h1 = u[base + 2]
  self.h2 = u[base + 3]
  self.pb = u[base + 4]
  self.nb = u[base + 5]
  self.db = u[base + 6]
  self.dn = u[base + 7]
  self.cur = u[base + 8]
  local n = u[base + 9]
  for k = n, 1, -1 do
    self.c[u[base + 8 + 2 * k]] = u[base + 9 + 2 * k]
  end
  self.sp = base
end
AiCheckers.prendre_coup = function(self)
  self.cur = self.cur + 1
  local m = self.pool[self.cur]
  if not (m) then
    m = {
      depart = {
        0,
        0
      },
      chemin = { },
      prises = { },
      nch = 0,
      npr = 0
    }
    self.pool[self.cur] = m
  end
  return m
end
AiCheckers.prendre_liste = function(self)
  self.cur = self.cur + 1
  local l = self.listes[self.cur]
  if not (l) then
    l = { }
    self.listes[self.cur] = l
  end
  for k = #l, 1, -1 do
    l[k] = nil
  end
  return l
end
AiCheckers.emettre = function(self, res)
  local n = self.chm_n
  local m = self:prendre_coup()
  m.depart[1] = XS[self.debut + 1]
  m.depart[2] = YS[self.debut + 1]
  for k = 1, n do
    local e = m.chemin[k]
    if not (e) then
      e = {
        0,
        0
      }
      m.chemin[k] = e
    end
    e[1] = XS[self.chm[k] + 1]
    e[2] = YS[self.chm[k] + 1]
    local ep = m.prises[k]
    if not (ep) then
      ep = {
        0,
        0
      }
      m.prises[k] = ep
    end
    ep[1] = XS[self.prs[k] + 1]
    ep[2] = YS[self.prs[k] + 1]
  end
  for k = n + 1, m.nch do
    m.chemin[k] = nil
  end
  for k = n + 1, m.npr do
    m.prises[k] = nil
  end
  m.nch = n
  m.npr = n
  res[#res + 1] = m
end
AiCheckers._chaine = function(self, st, b, code, res)
  local k = sauts_comptes(st, b, code)
  if k == 0 then
    self:emettre(res)
    return 
  end
  for i = 1, k do
    local d, n1, n2 = saut_ieme(st, b, code, i)
    self.chm_n = self.chm_n + 1
    self.chm[self.chm_n] = n2
    self.prs[self.chm_n] = n1
    local pf = POW[b + 1]
    local pt = POW[n2 + 1]
    local pq = POW[n1 + 1]
    local mf = bnot(pf)
    local mq = bnot(pq)
    st[code] = band(st[code], mf)
    st[5] = band(st[5], mf)
    st[6] = band(st[6], mf)
    st[8] = bor(st[8], pq)
    st[code] = bor(st[code], pt)
    st[5] = bor(st[5], pt)
    st[6] = bor(st[6], pt)
    self:_chaine(st, n2, code, res)
    local mt = bnot(pt)
    st[code] = band(st[code], mt)
    st[5] = band(st[5], mt)
    st[6] = band(st[6], mt)
    st[8] = band(st[8], mq)
    st[code] = bor(st[code], pf)
    st[5] = bor(st[5], pf)
    st[6] = bor(st[6], pf)
    self.chm_n = self.chm_n - 1
  end
end
AiCheckers.captures_existent = function(self)
  local occ = bor(bor(self.pb, self.nb), bor(self.db, self.dn))
  local empty = bnot(occ)
  if self.trait == 1 then
    local en = bor(self.nb, self.dn)
    local av = bor(self.pb, self.db)
    local t = band(step_UL(av), en)
    if band(step_UL(t), empty) ~= 0 then
      return true
    end
    t = band(step_UR(av), en)
    if band(step_UR(t), empty) ~= 0 then
      return true
    end
    t = band(step_DL(self.db), en)
    if band(step_DL(t), empty) ~= 0 then
      return true
    end
    t = band(step_DR(self.db), en)
    if band(step_DR(t), empty) ~= 0 then
      return true
    end
  else
    local en = bor(self.pb, self.db)
    local av = bor(self.nb, self.dn)
    local t = band(step_UL(self.dn), en)
    if band(step_UL(t), empty) ~= 0 then
      return true
    end
    t = band(step_UR(self.dn), en)
    if band(step_UR(t), empty) ~= 0 then
      return true
    end
    t = band(step_DL(av), en)
    if band(step_DL(t), empty) ~= 0 then
      return true
    end
    t = band(step_DR(av), en)
    if band(step_DR(t), empty) ~= 0 then
      return true
    end
  end
  return false
end
AiCheckers.captures_completes = function(self)
  local res = self:prendre_liste()
  if not (self:captures_existent()) then
    return res
  end
  local st = self.st
  st[1], st[2], st[3], st[4] = self.pb, self.nb, self.db, self.dn
  st[5] = bor(bor(self.pb, self.nb), bor(self.db, self.dn))
  if self.trait == 1 then
    st[6] = bor(self.pb, self.db)
  else
    st[6] = bor(self.nb, self.dn)
  end
  if self.trait == 1 then
    st[7] = bor(self.nb, self.dn)
  else
    st[7] = bor(self.pb, self.db)
  end
  st[8] = 0
  local blanc = self.trait == 1
  local own = st[6]
  while own ~= 0 do
    local l = band(own, -own)
    own = band(own, own - 1)
    local code
    if blanc then
      code = (band(st[1], l) ~= 0) and 1 or 3
    else
      code = (band(st[2], l) ~= 0) and 2 or 4
    end
    local b = ctz(l)
    if sauts_comptes(st, b, code) > 0 then
      self.debut = b
      self.chm_n = 0
      self:_chaine(st, b, code, res)
    end
  end
  if #res > 0 then
    local maxn = 0
    for _index_0 = 1, #res do
      local m = res[_index_0]
      maxn = math.max(maxn, m.npr)
    end
    local lu = 0
    for _index_0 = 1, #res do
      local m = res[_index_0]
      if m.npr == maxn then
        lu = lu + 1
        res[lu] = m
      end
    end
    for k = #res, lu + 1, -1 do
      res[k] = nil
    end
  end
  return res
end
AiCheckers.coups_tactiques = function(self)
  return self:captures_completes()
end
AiCheckers.coups = function(self)
  local res = self:captures_completes()
  if #res > 0 then
    return res
  end
  local occ = bor(bor(self.pb, self.nb), bor(self.db, self.dn))
  local blanc = self.trait == 1
  local own
  if blanc then
    own = bor(self.pb, self.db)
  else
    own = bor(self.nb, self.dn)
  end
  while own ~= 0 do
    local l = band(own, -own)
    own = band(own, own - 1)
    local code
    if blanc then
      code = (band(self.pb, l) ~= 0) and 1 or 3
    else
      code = (band(self.nb, l) ~= 0) and 2 or 4
    end
    local b = ctz(l)
    local _list_0 = DIRS[code]
    for _index_0 = 1, #_list_0 do
      local d = _list_0[_index_0]
      local n1 = NB[d][b + 1]
      if n1 >= 0 and band(occ, POW[n1 + 1]) == 0 then
        local m = self:prendre_coup()
        m.depart[1] = XS[b + 1]
        m.depart[2] = YS[b + 1]
        local e = m.chemin[1]
        if not (e) then
          e = {
            0,
            0
          }
          m.chemin[1] = e
        end
        e[1] = XS[n1 + 1]
        e[2] = YS[n1 + 1]
        for k = 2, m.nch do
          m.chemin[k] = nil
        end
        for k = 1, m.npr do
          m.prises[k] = nil
        end
        m.nch = 1
        m.npr = 0
        res[#res + 1] = m
      end
    end
  end
  return res
end
AiCheckers.fin = function(self)
  if not (self:captures_existent() or self:mobilite(self.trait) > 0) then
    return -MAT
  end
  return nil
end
AiCheckers.mobilite = function(self, joueur)
  local occ = bor(bor(self.pb, self.nb), bor(self.db, self.dn))
  local empty = bnot(occ)
  local k = 0
  if joueur == 1 then
    local p = self.pb
    k = popcount(band(step_UL(p), empty)) + popcount(band(step_UR(p), empty))
    local d = self.db
    k = k + popcount(band(step_UL(d), empty))
    k = k + popcount(band(step_UR(d), empty))
    k = k + popcount(band(step_DL(d), empty))
    k = k + popcount(band(step_DR(d), empty))
  else
    local p = self.nb
    k = popcount(band(step_DL(p), empty)) + popcount(band(step_DR(p), empty))
    local d = self.dn
    k = k + popcount(band(step_UL(d), empty))
    k = k + popcount(band(step_UR(d), empty))
    k = k + popcount(band(step_DL(d), empty))
    k = k + popcount(band(step_DR(d), empty))
  end
  return k
end
AiCheckers.evaluer = function(self)
  local sc = 0
  local bb = self.pb
  while bb ~= 0 do
    local l = band(bb, -bb)
    sc = sc + WPV[ctz(l) + 1]
    bb = band(bb, bb - 1)
  end
  bb = self.nb
  while bb ~= 0 do
    local l = band(bb, -bb)
    sc = sc - BPV[ctz(l) + 1]
    bb = band(bb, bb - 1)
  end
  bb = self.db
  while bb ~= 0 do
    local l = band(bb, -bb)
    sc = sc + KV[ctz(l) + 1]
    bb = band(bb, bb - 1)
  end
  bb = self.dn
  while bb ~= 0 do
    local l = band(bb, -bb)
    sc = sc - KV[ctz(l) + 1]
    bb = band(bb, bb - 1)
  end
  sc = sc + (2 * (self:mobilite(1)) - 2 * (self:mobilite(2)))
  if self.trait == 1 then
    return sc
  else
    return -sc
  end
end
AiCheckers.hachage = function(self)
  return self.h1, self.h2
end
AiCheckers.ordre = function(self, coup)
  return 100 * #coup.prises
end
AiCheckers.vers_clics = function(self, coup)
  local clics = {
    coup.depart
  }
  local _list_0 = coup.chemin
  for _index_0 = 1, #_list_0 do
    local p = _list_0[_index_0]
    clics[#clics + 1] = p
  end
  return clics
end
return AiCheckers
