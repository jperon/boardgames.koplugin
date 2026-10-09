local bxor
bxor = require("bit").bxor
local abs, floor
do
  local _obj_0 = math
  abs, floor = _obj_0.abs, _obj_0.floor
end
local Zobrist = require("zobrist")
local MAT = 1000000
local Zb = Zobrist.table(64, 5)
local Zs = Zobrist.table(2, 1)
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
local idx
idx = function(x, y)
  return (y - 1) * 8 + x
end
local valide
valide = function(x, y)
  return x >= 1 and x <= 8 and y >= 1 and y <= 8
end
local code_val
code_val = function(v)
  return (v == 1 and 1) or (v == 2 and 2) or (v == 11 and 3) or 4
end
do
  local _with_0 = { }
  _with_0.depuis_jeu = function(latr)
    local b = { }
    for y = 1, 8 do
      for x = 1, 8 do
        b[idx(x, y)] = latr.plateau[y][x]
      end
    end
    local o = {
      b = b,
      trait = latr.joueur,
      phase = latr.phase,
      pieces_placed = {
        latr.pieces_placed[1],
        latr.pieces_placed[2]
      },
      pile = { },
      h1 = 0,
      h2 = 0
    }
    setmetatable(o, {
      __index = _with_0.methodes
    })
    o:recalculer_hachage()
    return o
  end
  _with_0.MAT = MAT
  _with_0.methodes = {
    recalculer_hachage = function(self)
      self.h1, self.h2 = 0, 0
      for i = 1, 64 do
        local v = self.b[i]
        if v ~= 0 then
          self.h1 = bxor(self.h1, Zb[i][code_val(v)][1])
          self.h2 = bxor(self.h2, Zb[i][code_val(v)][2])
        end
      end
      if self.trait == 2 then
        self.h1 = bxor(self.h1, Zs[2][1][1])
        self.h2 = bxor(self.h2, Zs[2][1][2])
      end
    end,
    set_case = function(self, i, val)
      local old = self.b[i]
      if old == val then
        return 
      end
      self.b[i] = val
      if old ~= 0 then
        self.h1 = bxor(self.h1, Zb[i][code_val(old)][1])
        self.h2 = bxor(self.h2, Zb[i][code_val(old)][2])
      end
      if val ~= 0 then
        self.h1 = bxor(self.h1, Zb[i][code_val(val)][1])
        self.h2 = bxor(self.h2, Zb[i][code_val(val)][2])
      end
    end,
    basculer = function(self)
      self.h1 = bxor(self.h1, Zs[2][1][1])
      self.h2 = bxor(self.h2, Zs[2][1][2])
      self.trait = 3 - self.trait
    end,
    instantane = function(self)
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
        trait = self.trait,
        phase = self.phase,
        pp = {
          self.pieces_placed[1],
          self.pieces_placed[2]
        },
        h1 = self.h1,
        h2 = self.h2
      }
    end,
    annuler = function(self)
      local s = table.remove(self.pile)
      self.b = s.b
      self.trait = s.trait
      self.phase = s.phase
      self.pieces_placed = s.pp
      self.h1 = s.h1
      self.h2 = s.h2
    end,
    hachage = function(self)
      return self.h1, self.h2
    end,
    simples = function(self, x, y, t)
      local res = { }
      if not (self.b[idx(x, y)] == t) then
        return res
      end
      for _index_0 = 1, #DIRS do
        local d = DIRS[_index_0]
        local nx, ny = x + d[1], y + d[2]
        if valide(nx, ny) and self.b[idx(nx, ny)] == 0 then
          res[#res + 1] = {
            nx,
            ny
          }
        end
      end
      return res
    end,
    sauts = function(self, x, y, t)
      local res = { }
      if not (self.b[idx(x, y)] == t) then
        return res
      end
      local opp = 3 - t
      for _index_0 = 1, #DIRS do
        local d = DIRS[_index_0]
        local nx, ny = x + d[1], y + d[2]
        if valide(nx, ny) and self.b[idx(nx, ny)] ~= 0 then
          local lx, ly = nx + d[1], ny + d[2]
          if valide(lx, ly) and self.b[idx(lx, ly)] == 0 then
            local jumped = self.b[idx(nx, ny)]
            if jumped == opp then
              res[#res + 1] = {
                lx,
                ly,
                capture = {
                  nx,
                  ny
                }
              }
            elseif jumped == t or jumped == opp + 10 then
              res[#res + 1] = {
                lx,
                ly
              }
            end
          end
        end
      end
      return res
    end,
    get_moves = function(self, x, y, t)
      if not (self.b[idx(x, y)] == t) then
        return { }
      end
      local j = self:sauts(x, y, t)
      if #j > 0 then
        return j
      end
      return self:simples(x, y, t)
    end,
    captures_autour = function(self, x, y, t)
      local opp = 3 - t
      local dict = { }
      local _list_0 = {
        {
          x,
          y
        },
        {
          x - 1,
          y
        },
        {
          x + 1,
          y
        },
        {
          x,
          y - 1
        },
        {
          x,
          y + 1
        }
      }
      for _index_0 = 1, #_list_0 do
        local site = _list_0[_index_0]
        local ax, ay = site[1], site[2]
        if valide(ax, ay) and self.b[idx(ax, ay)] == opp then
          if ax > 1 and ax < 8 then
            if self.b[idx(ax - 1, ay)] == t and self.b[idx(ax + 1, ay)] == t then
              dict[idx(ax, ay)] = {
                ax,
                ay
              }
            end
          end
          if ay > 1 and ay < 8 then
            if self.b[idx(ax, ay - 1)] == t and self.b[idx(ax, ay + 1)] == t then
              dict[idx(ax, ay)] = {
                ax,
                ay
              }
            end
          end
          if ax == 1 and ay == 1 then
            if self.b[idx(1, 2)] == t and self.b[idx(2, 1)] == t then
              dict[idx(1, 1)] = {
                1,
                1
              }
            end
          elseif ax == 8 and ay == 1 then
            if self.b[idx(8, 2)] == t and self.b[idx(7, 1)] == t then
              dict[idx(8, 1)] = {
                8,
                1
              }
            end
          elseif ax == 1 and ay == 8 then
            if self.b[idx(1, 7)] == t and self.b[idx(2, 8)] == t then
              dict[idx(1, 8)] = {
                1,
                8
              }
            end
          elseif ax == 8 and ay == 8 then
            if self.b[idx(8, 7)] == t and self.b[idx(7, 8)] == t then
              dict[idx(8, 8)] = {
                8,
                8
              }
            end
          end
        end
      end
      return dict
    end,
    appliquer = function(self, sx, sy, tx, ty, cap)
      local t = self.trait
      local opp = 3 - t
      self:set_case(idx(sx, sy), 0)
      self:set_case(idx(tx, ty), t)
      if cap then
        self:set_case(idx(cap[1], cap[2]), opp + 10)
      end
      local dict = self:captures_autour(tx, ty, t)
      local liste = { }
      for i, c in pairs(dict) do
        liste[#liste + 1] = c
        self:set_case(i, opp + 10)
      end
      return liste
    end,
    retablir = function(self, sx, sy, tx, ty, cap, liste)
      local t = self.trait
      local opp = 3 - t
      for _index_0 = 1, #liste do
        local c = liste[_index_0]
        self:set_case(idx(c[1], c[2]), opp)
      end
      if cap then
        self:set_case(idx(cap[1], cap[2]), opp)
      end
      self:set_case(idx(tx, ty), 0)
      return self:set_case(idx(sx, sy), t)
    end,
    ajoute = function(self, l, v)
      local r = { }
      for _index_0 = 1, #l do
        local e = l[_index_0]
        r[#r + 1] = e
      end
      r[#r + 1] = v
      return r
    end,
    coups = function(self)
      local out = { }
      if self.phase == 1 then
        for y = 1, 8 do
          for x = 1, 8 do
            if self.b[idx(x, y)] == 0 then
              out[#out + 1] = {
                x,
                y
              }
            end
          end
        end
        return out
      end
      for y = 1, 8 do
        for x = 1, 8 do
          if self.b[idx(x, y)] == self.trait then
            self:premier(x, y, out)
          end
        end
      end
      return out
    end,
    premier = function(self, x, y, out)
      local _list_0 = self:get_moves(x, y, self.trait)
      for _index_0 = 1, #_list_0 do
        local m = _list_0[_index_0]
        if m.capture then
          local cap = m.capture
          local liste = self:appliquer(x, y, m[1], m[2], cap)
          out[#out + 1] = {
            depart = {
              x,
              y
            },
            chemin = {
              {
                m[1],
                m[2]
              }
            },
            prises = {
              {
                cap[1],
                cap[2]
              }
            }
          }
          self:continuation(m[1], m[2], {
            x,
            y
          }, {
            {
              m[1],
              m[2]
            }
          }, {
            {
              cap[1],
              cap[2]
            }
          }, out)
          self:retablir(x, y, m[1], m[2], cap, liste)
        else
          out[#out + 1] = {
            depart = {
              x,
              y
            },
            chemin = {
              {
                m[1],
                m[2]
              }
            },
            prises = { }
          }
        end
      end
    end,
    continuation = function(self, x, y, depart, chemin, prises, out)
      local _list_0 = self:sauts(x, y, self.trait)
      for _index_0 = 1, #_list_0 do
        local j = _list_0[_index_0]
        if j.capture then
          local cap = j.capture
          local liste = self:appliquer(x, y, j[1], j[2], cap)
          local c2 = self:ajoute(chemin, {
            j[1],
            j[2]
          })
          local p2 = self:ajoute(prises, {
            cap[1],
            cap[2]
          })
          out[#out + 1] = {
            depart = depart,
            chemin = c2,
            prises = p2
          }
          self:continuation(j[1], j[2], depart, c2, p2, out)
          self:retablir(x, y, j[1], j[2], cap, liste)
        else
          local c2 = self:ajoute(chemin, {
            j[1],
            j[2]
          })
          out[#out + 1] = {
            depart = depart,
            chemin = c2,
            prises = prises
          }
        end
      end
    end,
    jouer = function(self, coup)
      self.pile[#self.pile + 1] = self:instantane()
      if self.phase == 1 then
        self:set_case(idx(coup[1], coup[2]), self.trait)
        local _update_0 = self.trait
        self.pieces_placed[_update_0] = self.pieces_placed[_update_0] + 1
        if self.pieces_placed[1] == 20 and self.pieces_placed[2] == 20 then
          self.phase = 2
          if self.trait ~= 1 then
            self:basculer()
          end
        else
          self:basculer()
        end
        return 
      end
      local t = self.trait
      local opp = 3 - t
      local px, py = coup.depart[1], coup.depart[2]
      local _list_0 = coup.chemin
      for _index_0 = 1, #_list_0 do
        local step = _list_0[_index_0]
        local nx, ny = step[1], step[2]
        local dx, dy = nx - px, ny - py
        local jumped = nil
        if abs(dx) + abs(dy) == 2 then
          if self.b[idx(px + dx / 2, py + dy / 2)] == opp then
            jumped = {
              px + dx / 2,
              py + dy / 2
            }
          end
        end
        self:set_case(idx(px, py), 0)
        self:set_case(idx(nx, ny), t)
        if jumped then
          self:set_case(idx(jumped[1], jumped[2]), opp + 10)
        end
        local dict = self:captures_autour(nx, ny, t)
        for i, c in pairs(dict) do
          self:set_case(i, opp + 10)
        end
        px, py = nx, ny
      end
      return self:basculer()
    end,
    coup_possible = function(self, t)
      for y = 1, 8 do
        for x = 1, 8 do
          if self.b[idx(x, y)] == t then
            if #self:get_moves(x, y, t) > 0 then
              return true
            end
          end
        end
      end
      return false
    end,
    fin = function(self)
      if self.phase ~= 2 then
        return nil
      end
      local t = self.trait
      local wc, bc = 0, 0
      for i = 1, 64 do
        local v = self.b[i]
        if v == 1 or v == 11 then
          wc = wc + 1
        elseif v == 2 or v == 22 then
          bc = bc + 1
        end
      end
      if wc == 1 or bc == 1 then
        local winner = wc == 1 and 2 or 1
        return winner == t and MAT or -MAT
      end
      if not (self:coup_possible(t)) then
        return -MAT
      end
      return nil
    end,
    bonus_centre = function(self, i)
      local x = (i - 1) % 8 + 1
      local y = floor((i - 1) / 8) + 1
      local d = abs(x - 4.5) + abs(y - 4.5)
      return floor(7 - d)
    end,
    mobilite = function(self, t)
      local n = 0
      for y = 1, 8 do
        for x = 1, 8 do
          if self.b[idx(x, y)] == t then
            n = n + #self:get_moves(x, y, t)
          end
        end
      end
      return n
    end,
    evaluer = function(self)
      local t = self.trait
      local opp = 3 - t
      local s = 0
      if self.phase == 1 then
        for i = 1, 64 do
          local v = self.b[i]
          if v == t then
            s = s + (100 + self:bonus_centre(i))
          elseif v == opp then
            s = s - (100 + self:bonus_centre(i))
          end
        end
        return s
      end
      for i = 1, 64 do
        local v = self.b[i]
        if v == t then
          s = s + 100
        elseif v == opp then
          s = s - 100
        end
      end
      return s + 3 * (self:mobilite(t) - self:mobilite(opp))
    end,
    ordre = function(self, coup)
      if self.phase == 1 then
        return self:bonus_centre(idx(coup[1], coup[2]))
      end
      local n = 100 * #coup.prises
      local last = coup.chemin[#coup.chemin]
      return n + self:bonus_centre(idx(last[1], last[2]))
    end,
    vers_clics = function(self, coup)
      if self.phase == 1 then
        return {
          {
            coup[1],
            coup[2]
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
