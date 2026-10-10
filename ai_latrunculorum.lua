local bxor
bxor = require("bit").bxor
local abs, floor
do
  local _obj_0 = math
  abs, floor = _obj_0.abs, _obj_0.floor
end
local Zobrist = require("zobrist")
local MAT = 1000000
local ZB = Zobrist.table(64, 5)
local ZS = Zobrist.table(2, 1)
local DIRS = {
  {
    1,
    0
  },
  {
    -1,
    0
  },
  {
    0,
    1
  },
  {
    0,
    -1
  }
}
local XI, YI = { }, { }
for i = 1, 64 do
  XI[i] = ((i - 1) % 8) + 1
  YI[i] = floor((i - 1) / 8) + 1
end
local idx
idx = function(x, y)
  return (y - 1) * 8 + x
end
local dans
dans = function(x, y)
  return x >= 1 and x <= 8 and y >= 1 and y <= 8
end
do
  local _with_0 = { }
  _with_0.MAT = MAT
  _with_0.nouveau = function(opts)
    local o = {
      b = (function()
        local _accum_0 = { }
        local _len_0 = 1
        for _ = 1, 64 do
          _accum_0[_len_0] = 0
          _len_0 = _len_0 + 1
        end
        return _accum_0
      end)(),
      src = { },
      trait = 1,
      phase = 1,
      pp = {
        0,
        0
      },
      pile = { },
      h1 = 0,
      h2 = 0,
      nul_apres = (opts and opts.nul_apres) or 60,
      demi_sans_capture = 0,
      raison = nil
    }
    setmetatable(o, {
      __index = _with_0.methodes
    })
    o:recalculer_hachage()
    return o
  end
  _with_0.depuis_jeu = function(latr)
    local o = _with_0.nouveau()
    for y = 1, 8 do
      for x = 1, 8 do
        local v = latr.plateau[y][x]
        o.b[idx(x, y)] = (v == 11 and 3) or (v == 22 and 4) or v
      end
    end
    o.trait = latr.joueur
    o.phase = latr.phase
    o.pp = {
      latr.pieces_placed[1],
      latr.pieces_placed[2]
    }
    o:recalculer_hachage()
    return o
  end
  _with_0.methodes = {
    recalculer_hachage = function(self)
      local h1, h2 = 0, 0
      for i = 1, 64 do
        local v = self.b[i]
        if v ~= 0 then
          h1 = bxor(h1, ZB[i][v][1])
          h2 = bxor(h2, ZB[i][v][2])
        end
      end
      if self.trait == 2 then
        h1 = bxor(h1, ZS[2][1][1])
        h2 = bxor(h2, ZS[2][1][2])
      end
      self.h1, self.h2 = h1, h2
    end,
    hachage = function(self)
      return self.h1, self.h2
    end,
    pieces_a_retirer = function(self)
      local code = self.trait + 2
      local res = { }
      for i = 1, 64 do
        if self.b[i] == code then
          res[#res + 1] = {
            XI[i],
            YI[i]
          }
        end
      end
      return res
    end,
    coups = function(self)
      local out = { }
      if self.phase == 1 then
        for y = 1, 8 do
          for x = 1, 8 do
            if self.b[idx(x, y)] == 0 then
              out[#out + 1] = {
                type = "placement",
                x = x,
                y = y
              }
            end
          end
        end
        return out
      end
      return error("coups phase 2 non implemente")
    end,
    _instantane = function(self)
      local src2 = { }
      for i, v in pairs(self.src) do
        src2[i] = v
      end
      return {
        b = (function()
          local _accum_0 = { }
          local _len_0 = 1
          local _list_0 = self.b
          for _index_0 = 1, #_list_0 do
            local v = _list_0[_index_0]
            _accum_0[_len_0] = v
            _len_0 = _len_0 + 1
          end
          return _accum_0
        end)(),
        src = src2,
        trait = self.trait,
        phase = self.phase,
        pp = {
          self.pp[1],
          self.pp[2]
        },
        h1 = self.h1,
        h2 = self.h2,
        demi = self.demi_sans_capture,
        raison = self.raison
      }
    end,
    jouer = function(self, coup)
      self.pile[#self.pile + 1] = self:_instantane()
      if self.phase == 1 then
        local i = idx(coup.x, coup.y)
        if self.b[i] ~= 0 then
          error("pose occupee")
        end
        self.b[i] = self.trait
        local _update_0 = self.trait
        self.pp[_update_0] = self.pp[_update_0] + 1
        if self.pp[1] == 20 and self.pp[2] == 20 then
          self.phase = 2
          self.trait = 1
        else
          self.trait = 3 - self.trait
        end
        self:recalculer_hachage()
        return 
      end
      return error("jouer phase 2 non implemente")
    end,
    annuler = function(self)
      local s = table.remove(self.pile)
      if not s then
        error("annuler! sans coup")
      end
      self.b = s.b
      self.src = s.src
      self.trait = s.trait
      self.phase = s.phase
      self.pp = s.pp
      self.h1 = s.h1
      self.h2 = s.h2
      self.demi_sans_capture = s.demi
      self.raison = s.raison
    end,
    fin = function(self)
      return nil
    end,
    evaluer = function(self)
      return 0
    end,
    ordre = function(self, coup)
      return 0
    end,
    vers_clics = function(self, coup)
      if coup.type == "placement" then
        return {
          {
            coup.x,
            coup.y
          }
        }
      end
      local r = {
        {
          coup.depart[1],
          coup.depart[2]
        }
      }
      local _list_0 = coup.chemin
      for _index_0 = 1, #_list_0 do
        local s = _list_0[_index_0]
        r[#r + 1] = {
          s[1],
          s[2]
        }
      end
      return r
    end
  }
  return _with_0
end
