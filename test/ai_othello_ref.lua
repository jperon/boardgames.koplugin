local bxor
bxor = require("bit").bxor
local Zobrist = require("zobrist")
local floor
floor = math.floor
local MAT = 1000000
local Z = Zobrist.table(64, 2)
local DX = {
  -1,
  -1,
  -1,
  0,
  0,
  1,
  1,
  1
}
local DY = {
  -1,
  0,
  1,
  -1,
  1,
  -1,
  0,
  1
}
local XI, YI = { }, { }
for i = 1, 64 do
  XI[i] = ((i - 1) % 8) + 1
  YI[i] = floor((i - 1) / 8) + 1
end
local CORNERS = {
  1,
  8,
  57,
  64
}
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
local scr = { }
local retournes_de
retournes_de = function(c, p, i)
  local autre = 3 - p
  local x, y = XI[i], YI[i]
  local tout = nil
  for d = 1, 8 do
    local _x, _y = x + DX[d], y + DY[d]
    local n = 0
    while _x >= 1 and _x <= 8 and _y >= 1 and _y <= 8 and c[(_y - 1) * 8 + _x] == autre do
      n = n + 1
      scr[n] = (_y - 1) * 8 + _x
      _x = _x + DX[d]
      _y = _y + DY[d]
    end
    if n > 0 and _x >= 1 and _x <= 8 and _y >= 1 and _y <= 8 and c[(_y - 1) * 8 + _x] == p then
      tout = tout or { }
      for k = 1, n do
        tout[#tout + 1] = scr[k]
      end
    end
  end
  return tout
end
local cases_de
cases_de = function(c, p)
  local res = { }
  for i = 1, 64 do
    if c[i] == 0 then
      if retournes_de(c, p, i) then
        res[#res + 1] = i
      end
    end
  end
  return res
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
      pile = { },
      h1 = 0,
      h2 = 0,
      n = {
        0,
        0
      }
    }
    for y = 1, 8 do
      for x = 1, 8 do
        local i = (y - 1) * 8 + x
        local v = plateau[y][x]
        j.c[i] = v
        if v > 0 then
          local _update_0 = v
          j.n[_update_0] = j.n[_update_0] + 1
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
      self.ccoups = cases_de(self.c, self.trait)
      self.ccoups_adv = nil
    end,
    _coups_adv = function(self)
      if not (self:_valide()) then
        self:_remplir()
      end
      self.ccoups_adv = self.ccoups_adv or cases_de(self.c, 3 - self.trait)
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
      local autre = 3 - p
      local entree = {
        trait = p,
        passe = coup == 0,
        case = coup
      }
      if coup ~= 0 then
        local r = retournes_de(self.c, p, coup)
        if not r then
          error("coup illegal " .. tostring(coup))
        end
        self.c[coup] = p
        self.h1 = bxor(self.h1, Z[coup][p][1])
        self.h2 = bxor(self.h2, Z[coup][p][2])
        local _update_0 = p
        self.n[_update_0] = self.n[_update_0] + 1
        for _index_0 = 1, #r do
          local t = r[_index_0]
          self.c[t] = p
          self.h1 = bxor(self.h1, Z[t][autre][1], Z[t][p][1])
          self.h2 = bxor(self.h2, Z[t][autre][2], Z[t][p][2])
          local _update_1 = autre
          self.n[_update_1] = self.n[_update_1] - 1
          local _update_2 = p
          self.n[_update_2] = self.n[_update_2] + 1
        end
        entree.retournes = r
      end
      self.pile[#self.pile + 1] = entree
      self.trait = autre
    end,
    annuler = function(self)
      local e = table.remove(self.pile)
      self.trait = e.trait
      if not (e.passe) then
        local autre = 3 - e.trait
        self.c[e.case] = 0
        self.h1 = bxor(self.h1, Z[e.case][e.trait][1])
        self.h2 = bxor(self.h2, Z[e.case][e.trait][2])
        local _update_0 = e.trait
        self.n[_update_0] = self.n[_update_0] - 1
        local _list_0 = e.retournes
        for _index_0 = 1, #_list_0 do
          local t = _list_0[_index_0]
          self.c[t] = autre
          self.h1 = bxor(self.h1, Z[t][e.trait][1], Z[t][autre][1])
          self.h2 = bxor(self.h2, Z[t][e.trait][2], Z[t][autre][2])
          local _update_1 = autre
          self.n[_update_1] = self.n[_update_1] + 1
          local _update_2 = e.trait
          self.n[_update_2] = self.n[_update_2] - 1
        end
      end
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
      if self.n[1] + self.n[2] >= 56 then
        return (self.n[self.trait] - self.n[3 - self.trait]) * 100
      end
      local s = 0
      for i = 1, 64 do
        local v = self.c[i]
        if v == self.trait then
          s = s + POIDS_I[i]
        elseif v > 0 then
          s = s - POIDS_I[i]
        end
      end
      local coups = self:coups()
      local mes = (coups[1] == 0) and 0 or #coups
      s = s + (10 * (mes - #self:_coups_adv()))
      local coins = 0
      for _index_0 = 1, #CORNERS do
        local i = CORNERS[_index_0]
        local v = self.c[i]
        if v == self.trait then
          coins = coins + 1
        elseif v > 0 then
          coins = coins - 1
        end
      end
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
