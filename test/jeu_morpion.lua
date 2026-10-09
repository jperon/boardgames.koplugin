local bxor
bxor = require("bit").bxor
local Zobrist = require("zobrist")
local MAT = 1000000
local LIGNES = {
  {
    1,
    2,
    3
  },
  {
    4,
    5,
    6
  },
  {
    7,
    8,
    9
  },
  {
    1,
    4,
    7
  },
  {
    2,
    5,
    8
  },
  {
    3,
    6,
    9
  },
  {
    1,
    5,
    9
  },
  {
    3,
    5,
    7
  }
}
local Z = Zobrist.table(9, 2)
do
  local _with_0 = { }
  _with_0.nouveau = function(cases)
    local j = {
      c = { },
      trait = 1,
      pile = { },
      h1 = 0,
      h2 = 0
    }
    local nx, no = 0, 0
    for i = 1, 9 do
      local ch = cases:sub(i, i)
      local v = (ch == "X" and 1) or (ch == "O" and 2) or 0
      j.c[i] = v
      if v == 1 then
        nx = nx + 1
      end
      if v == 2 then
        no = no + 1
      end
      if v > 0 then
        j.h1 = bxor(j.h1, Z[i][v][1])
        j.h2 = bxor(j.h2, Z[i][v][2])
      end
    end
    j.trait = nx > no and 2 or 1
    setmetatable(j, {
      __index = _with_0.methodes
    })
    return j
  end
  _with_0.methodes = {
    gagnant = function(self)
      for _index_0 = 1, #LIGNES do
        local l = LIGNES[_index_0]
        local v = self.c[l[1]]
        if v > 0 and v == self.c[l[2]] and v == self.c[l[3]] then
          return v
        end
      end
    end,
    coups = function(self)
      if self:gagnant() then
        return { }
      end
      local _accum_0 = { }
      local _len_0 = 1
      for i = 1, 9 do
        if self.c[i] == 0 then
          _accum_0[_len_0] = i
          _len_0 = _len_0 + 1
        end
      end
      return _accum_0
    end,
    jouer = function(self, i)
      self.c[i] = self.trait
      self.h1 = bxor(self.h1, Z[i][self.trait][1])
      self.h2 = bxor(self.h2, Z[i][self.trait][2])
      self.pile[#self.pile + 1] = i
      self.trait = 3 - self.trait
    end,
    annuler = function(self)
      local i = table.remove(self.pile)
      self.trait = 3 - self.trait
      self.h1 = bxor(self.h1, Z[i][self.trait][1])
      self.h2 = bxor(self.h2, Z[i][self.trait][2])
      self.c[i] = 0
    end,
    fin = function(self)
      do
        local g = self:gagnant()
        if g then
          return g == self.trait and MAT or -MAT
        end
      end
      for i = 1, 9 do
        if self.c[i] == 0 then
          return nil
        end
      end
      return 0
    end,
    evaluer = function(self)
      return 0
    end,
    hachage = function(self)
      return self.h1, self.h2
    end
  }
  return _with_0
end
