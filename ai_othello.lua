local band, bor, bxor, bnot, lshift, rshift
do
  local _obj_0 = require("bit")
  band, bor, bxor, bnot, lshift, rshift = _obj_0.band, _obj_0.bor, _obj_0.bxor, _obj_0.bnot, _obj_0.lshift, _obj_0.rshift
end
local Zobrist = require("zobrist")
local floor
floor = math.floor
local MAT = 1000000
local Z = Zobrist.table(64, 2)
local XI, YI = { }, { }
for i = 1, 64 do
  XI[i] = ((i - 1) % 8) + 1
  YI[i] = floor((i - 1) / 8) + 1
end
local BITL, BITH = { }, { }
for i = 1, 64 do
  if i <= 32 then
    BITL[i] = lshift(1, i - 1)
    BITH[i] = 0
  else
    BITL[i] = 0
    BITH[i] = lshift(1, i - 33)
  end
end
local POP, CTZ = { }, { }
for b = 0, 255 do
  local n, x = 0, b
  while x > 0 do
    n = n + band(x, 1)
    x = rshift(x, 1)
  end
  POP[b] = n
  if b > 0 then
    x = b
    local c = 0
    while band(x, 1) == 0 do
      x = rshift(x, 1)
      c = c + 1
    end
    CTZ[b] = c
  end
end
local pop32
pop32 = function(w)
  return POP[band(w, 0xff)] + POP[band(rshift(w, 8), 0xff)] + POP[band(rshift(w, 16), 0xff)] + POP[band(rshift(w, 24), 0xff)]
end
local idx32
idx32 = function(w)
  local b = band(w, 0xff)
  if b ~= 0 then
    return CTZ[b]
  else
    b = band(rshift(w, 8), 0xff)
    if b ~= 0 then
      return 8 + CTZ[b]
    else
      b = band(rshift(w, 16), 0xff)
      if b ~= 0 then
        return 16 + CTZ[b]
      else
        return 24 + CTZ[band(rshift(w, 24), 0xff)]
      end
    end
  end
end
local M1, M8 = 0x01010101, 0x80808080
local NM1, NM8 = bnot(M1), bnot(M8)
local DIRK = {
  1,
  -1,
  -8,
  8,
  -7,
  -9,
  9,
  7
}
local DIRM = {
  NM1,
  NM8,
  -1,
  -1,
  NM1,
  NM8,
  NM1,
  NM8
}
local gl
gl = function(lo, hi, k, ml, mh)
  if k > 0 then
    return band(lshift(lo, k), ml), band(bor(lshift(hi, k), rshift(lo, 32 - k)), mh)
  else
    local kk = -k
    return band(bor(rshift(lo, kk), lshift(hi, 32 - kk)), ml), band(rshift(hi, kk), mh)
  end
end
local lister
lister = function(lo, hi)
  local res = { }
  local w = lo
  while w ~= 0 do
    res[#res + 1] = idx32(w) + 1
    w = band(w, w - 1)
  end
  w = hi
  while w ~= 0 do
    res[#res + 1] = 33 + idx32(w)
    w = band(w, w - 1)
  end
  return res
end
local parts
parts = function(trait, b1_lo, b1_hi, b2_lo, b2_hi)
  if trait == 1 then
    return b1_lo, b1_hi, b2_lo, b2_hi
  else
    return b2_lo, b2_hi, b1_lo, b1_hi
  end
end
local gen_coups
gen_coups = function(Plo, Phi, Olo, Ohi)
  local e_lo, e_hi = bnot(bor(Plo, Olo)), bnot(bor(Phi, Ohi))
  local mo_lo, mo_hi = 0, 0
  for d = 1, 8 do
    local k, m = DIRK[d], DIRM[d]
    local x_lo, x_hi = gl(Plo, Phi, k, m, m)
    x_lo, x_hi = band(x_lo, Olo), band(x_hi, Ohi)
    for _ = 1, 6 do
      local n_lo, n_hi = gl(x_lo, x_hi, k, m, m)
      x_lo = bor(x_lo, band(n_lo, Olo))
      x_hi = bor(x_hi, band(n_hi, Ohi))
    end
    local f_lo, f_hi = gl(x_lo, x_hi, k, m, m)
    mo_lo = bor(mo_lo, band(f_lo, e_lo))
    mo_hi = bor(mo_hi, band(f_hi, e_hi))
  end
  return mo_lo, mo_hi
end
local retourne
retourne = function(m_lo, m_hi, Plo, Phi, Olo, Ohi)
  local fl_lo, fl_hi = 0, 0
  for d = 1, 8 do
    local k, m = DIRK[d], DIRM[d]
    local c_lo, c_hi = gl(m_lo, m_hi, k, m, m)
    c_lo, c_hi = band(c_lo, Olo), band(c_hi, Ohi)
    if c_lo ~= 0 or c_hi ~= 0 then
      local f_lo, f_hi = c_lo, c_hi
      while true do
        local n_lo, n_hi = gl(f_lo, f_hi, k, m, m)
        n_lo, n_hi = band(n_lo, Olo), band(n_hi, Ohi)
        if n_lo == 0 and n_hi == 0 then
          break
        end
        c_lo, c_hi = bor(c_lo, n_lo), bor(c_hi, n_hi)
        f_lo, f_hi = n_lo, n_hi
      end
      local t_lo, t_hi = gl(c_lo, c_hi, k, m, m)
      if band(t_lo, Plo) ~= 0 or band(t_hi, Phi) ~= 0 then
        fl_lo, fl_hi = bor(fl_lo, c_lo), bor(fl_hi, c_hi)
      end
    end
  end
  return fl_lo, fl_hi
end
local POIDS = {
  {
    100,
    -10,
    10,
    10,
    10,
    10,
    -10,
    100
  },
  {
    -10,
    -25,
    -1,
    -1,
    -1,
    -1,
    -25,
    -10
  },
  {
    10,
    -1,
    1,
    1,
    1,
    1,
    -1,
    10
  },
  {
    10,
    -1,
    1,
    1,
    1,
    1,
    -1,
    10
  },
  {
    10,
    -1,
    1,
    1,
    1,
    1,
    -1,
    10
  },
  {
    10,
    -1,
    1,
    1,
    1,
    1,
    -1,
    10
  },
  {
    -10,
    -25,
    -1,
    -1,
    -1,
    -1,
    -25,
    -10
  },
  {
    100,
    -10,
    10,
    10,
    10,
    10,
    -10,
    100
  }
}
local POIDS_I = { }
for y = 1, 8 do
  for x = 1, 8 do
    POIDS_I[(y - 1) * 8 + x] = POIDS[y][x]
  end
end
local CLS = { }
local CLS_MAP = { }
for i = 1, 64 do
  local v = POIDS_I[i]
  local row = CLS_MAP[v]
  if not (row) then
    row = {
      v,
      0,
      0
    }
    CLS_MAP[v] = row
    CLS[#CLS + 1] = row
  end
  if i <= 32 then
    row[2] = bor(row[2], lshift(1, i - 1))
  else
    row[3] = bor(row[3], lshift(1, i - 33))
  end
end
local CORNERS = {
  1,
  8,
  57,
  64
}
local COR_LO, COR_HI = 0, 0
for _index_0 = 1, #CORNERS do
  local i = CORNERS[_index_0]
  if i <= 32 then
    COR_LO = bor(COR_LO, lshift(1, i - 1))
  else
    COR_HI = bor(COR_HI, lshift(1, i - 33))
  end
end
do
  local _with_0 = { }
  _with_0.MAT = MAT
  _with_0.depuis_plateau = function(plateau, joueur)
    if joueur ~= 1 and joueur ~= 2 then
      error("joueur invalide " .. tostring(joueur))
    end
    local j = {
      c = { },
      trait = joueur,
      pile = 0,
      h1 = 0,
      h2 = 0,
      n = {
        0,
        0
      },
      b1_lo = 0,
      b1_hi = 0,
      b2_lo = 0,
      b2_hi = 0,
      hflips = { },
      hflips_n = 0,
      hcase = { },
      hpas = { },
      hoff = { },
      hn = { }
    }
    for y = 1, 8 do
      for x = 1, 8 do
        local i = (y - 1) * 8 + x
        local v = plateau[y][x]
        j.c[i] = v
        if v > 0 then
          local _update_0 = v
          j.n[_update_0] = j.n[_update_0] + 1
          if i <= 32 then
            if v == 1 then
              j.b1_lo = bor(j.b1_lo, lshift(1, i - 1))
            else
              j.b2_lo = bor(j.b2_lo, lshift(1, i - 1))
            end
          else
            if v == 1 then
              j.b1_hi = bor(j.b1_hi, lshift(1, i - 33))
            else
              j.b2_hi = bor(j.b2_hi, lshift(1, i - 33))
            end
          end
          j.h1 = bxor(j.h1, Z[i][v][1])
          j.h2 = bxor(j.h2, Z[i][v][2])
        end
      end
    end
    setmetatable(j, {
      __index = _with_0.methodes
    })
    return j
  end
  _with_0.methodes = {
    vers_xy = function(self, coup)
      if coup == 0 then
        return nil
      end
      return XI[coup], YI[coup]
    end,
    _valide = function(self)
      return self.ch1 == self.h1 and self.ch2 == self.h2 and self.ctrait == self.trait
    end,
    _remplir = function(self)
      self.ch1, self.ch2, self.ctrait = self.h1, self.h2, self.trait
      local Plo, Phi, Olo, Ohi = parts(self.trait, self.b1_lo, self.b1_hi, self.b2_lo, self.b2_hi)
      local mo_lo, mo_hi = gen_coups(Plo, Phi, Olo, Ohi)
      self.cm_lo, self.cm_hi = mo_lo, mo_hi
      self.cnn = pop32(mo_lo) + pop32(mo_hi)
      self.ccoups = lister(mo_lo, mo_hi)
      self.ccoups_adv = nil
    end,
    _coups_adv = function(self)
      if not (self:_valide()) then
        self:_remplir()
      end
      if not (self.ccoups_adv) then
        local Alo, Ahi, Blo, Bhi = parts((3 - self.trait), self.b1_lo, self.b1_hi, self.b2_lo, self.b2_hi)
        local mo_lo, mo_hi = gen_coups(Alo, Ahi, Blo, Bhi)
        self.cnn_adv = pop32(mo_lo) + pop32(mo_hi)
        self.ccoups_adv = lister(mo_lo, mo_hi)
      end
      return self.ccoups_adv
    end,
    coups = function(self)
      if not (self:_valide()) then
        self:_remplir()
      end
      if #self.ccoups == 0 and #self:_coups_adv() > 0 then
        self.ccoups = {
          0
        }
      end
      return self.ccoups
    end,
    jouer = function(self, coup)
      local p = self.trait
      local o = 3 - p
      self.pile = self.pile + 1
      local k = self.pile
      self.hcase[k] = coup
      if coup == 0 then
        self.hpas[k] = true
        self.hn[k] = 0
        self.hoff[k] = self.hflips_n + 1
        self.trait = o
        return 
      end
      self.hpas[k] = false
      self.hoff[k] = self.hflips_n + 1
      local m_lo, m_hi = BITL[coup], BITH[coup]
      local Plo, Phi, Olo, Ohi = parts(p, self.b1_lo, self.b1_hi, self.b2_lo, self.b2_hi)
      local fl_lo, fl_hi = retourne(m_lo, m_hi, Plo, Phi, Olo, Ohi)
      local pose_lo, pose_hi = bor(m_lo, fl_lo), bor(m_hi, fl_hi)
      if p == 1 then
        self.b1_lo, self.b1_hi = bor(Plo, pose_lo), bor(Phi, pose_hi)
        self.b2_lo, self.b2_hi = band(Olo, bnot(pose_lo)), band(Ohi, bnot(pose_hi))
      else
        self.b2_lo, self.b2_hi = bor(Plo, pose_lo), bor(Phi, pose_hi)
        self.b1_lo, self.b1_hi = band(Olo, bnot(pose_lo)), band(Ohi, bnot(pose_hi))
      end
      self.c[coup] = p
      self.h1 = bxor(self.h1, Z[coup][p][1])
      self.h2 = bxor(self.h2, Z[coup][p][2])
      local _update_0 = p
      self.n[_update_0] = self.n[_update_0] + 1
      local t = self.hflips_n
      local w = fl_lo
      while w ~= 0 do
        local sq = idx32(w) + 1
        w = band(w, w - 1)
        t = t + 1
        self.hflips[t] = sq
        self.c[sq] = p
        self.h1 = bxor(self.h1, Z[sq][o][1], Z[sq][p][1])
        self.h2 = bxor(self.h2, Z[sq][o][2], Z[sq][p][2])
        local _update_1 = o
        self.n[_update_1] = self.n[_update_1] - 1
        local _update_2 = p
        self.n[_update_2] = self.n[_update_2] + 1
      end
      w = fl_hi
      while w ~= 0 do
        local sq = idx32(w) + 33
        w = band(w, w - 1)
        t = t + 1
        self.hflips[t] = sq
        self.c[sq] = p
        self.h1 = bxor(self.h1, Z[sq][o][1], Z[sq][p][1])
        self.h2 = bxor(self.h2, Z[sq][o][2], Z[sq][p][2])
        local _update_1 = o
        self.n[_update_1] = self.n[_update_1] - 1
        local _update_2 = p
        self.n[_update_2] = self.n[_update_2] + 1
      end
      self.hn[k] = t - (self.hoff[k] - 1)
      self.hflips_n = t
      self.trait = o
    end,
    annuler = function(self)
      local k = self.pile
      self.pile = self.pile - 1
      local coup = self.hcase[k]
      if self.hpas[k] then
        self.trait = 3 - self.trait
        return 
      end
      local p = 3 - self.trait
      local o = self.trait
      self.trait = p
      local Plo, Phi, Olo, Ohi = parts(p, self.b1_lo, self.b1_hi, self.b2_lo, self.b2_hi)
      Plo, Phi = band(Plo, bnot(BITL[coup])), band(Phi, bnot(BITH[coup]))
      self.c[coup] = 0
      self.h1 = bxor(self.h1, Z[coup][p][1])
      self.h2 = bxor(self.h2, Z[coup][p][2])
      local _update_0 = p
      self.n[_update_0] = self.n[_update_0] - 1
      local off = self.hoff[k]
      local fin = off + self.hn[k] - 1
      for j = off, fin do
        local sq = self.hflips[j]
        Plo = band(Plo, bnot(BITL[sq]))
        Phi = band(Phi, bnot(BITH[sq]))
        Olo = bor(Olo, BITL[sq])
        Ohi = bor(Ohi, BITH[sq])
        self.c[sq] = o
        self.h1 = bxor(self.h1, Z[sq][p][1], Z[sq][o][1])
        self.h2 = bxor(self.h2, Z[sq][p][2], Z[sq][o][2])
        local _update_1 = p
        self.n[_update_1] = self.n[_update_1] - 1
        local _update_2 = o
        self.n[_update_2] = self.n[_update_2] + 1
      end
      if p == 1 then
        self.b1_lo, self.b1_hi, self.b2_lo, self.b2_hi = Plo, Phi, Olo, Ohi
      else
        self.b2_lo, self.b2_hi, self.b1_lo, self.b1_hi = Plo, Phi, Olo, Ohi
      end
      self.hflips_n = off - 1
    end,
    fin = function(self)
      local coups = self:coups()
      if #coups > 0 then
        return nil
      end
      local diff = self.n[self.trait] - self.n[3 - self.trait]
      if diff > 0 then
        return MAT
      elseif diff < 0 then
        return -MAT
      else
        return 0
      end
    end,
    evaluer = function(self)
      local n = self.n
      if n[1] + n[2] >= 56 then
        return (n[self.trait] - n[3 - self.trait]) * 100
      end
      local Plo, Phi, Olo, Ohi = parts(self.trait, self.b1_lo, self.b1_hi, self.b2_lo, self.b2_hi)
      local s = 0
      for _index_0 = 1, #CLS do
        local cl = CLS[_index_0]
        s = s + (cl[1] * (pop32(band(Plo, cl[2])) + pop32(band(Phi, cl[3])) - pop32(band(Olo, cl[2])) - pop32(band(Ohi, cl[3]))))
      end
      self:coups()
      self:_coups_adv()
      s = s + (10 * (self.cnn - self.cnn_adv))
      local coins = pop32(band(Plo, COR_LO)) + pop32(band(Phi, COR_HI)) - pop32(band(Olo, COR_LO)) - pop32(band(Ohi, COR_HI))
      return s + 500 * coins
    end,
    ordre = function(self, coup)
      return POIDS_I[coup] or 0
    end,
    hachage = function(self)
      return self.h1, self.h2
    end
  }
  return _with_0
end
