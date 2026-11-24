local bxor
bxor = require("bit").bxor
local abs, floor
do
  local _obj_0 = math
  abs, floor = _obj_0.abs, _obj_0.floor
end
local concat
concat = table.concat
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
local bonus_centre
bonus_centre = function(i)
  local d = abs(XI[i] - 4.5) + abs(YI[i] - 4.5)
  return floor(7 - d)
end
local encercle_dans
encercle_dans = function(w, pos, cap)
  local x, y = XI[pos], YI[pos]
  if x > 1 and x < 8 and w[idx(x - 1, y)] == cap and w[idx(x + 1, y)] == cap then
    return true
  end
  if y > 1 and y < 8 and w[idx(x, y - 1)] == cap and w[idx(x, y + 1)] == cap then
    return true
  end
  if x == 1 and y == 1 then
    return w[idx(2, 1)] == cap and w[idx(1, 2)] == cap
  end
  if x == 8 and y == 1 then
    return w[idx(8, 2)] == cap and w[idx(7, 1)] == cap
  end
  if x == 1 and y == 8 then
    return w[idx(1, 7)] == cap and w[idx(2, 8)] == cap
  end
  if x == 8 and y == 8 then
    return w[idx(8, 7)] == cap and w[idx(7, 8)] == cap
  end
  return false
end
local sauts_depuis
sauts_depuis = function(w, i, t)
  local x, y = XI[i], YI[i]
  local res = { }
  for _index_0 = 1, #DIRS do
    local d = DIRS[_index_0]
    local nx, ny = x + d[1], y + d[2]
    if dans(nx, ny) and w[idx(nx, ny)] == t then
      local lx, ly = nx + d[1], ny + d[2]
      if dans(lx, ly) and w[idx(lx, ly)] == 0 then
        res[#res + 1] = {
          dest = idx(lx, ly),
          saute = idx(nx, ny)
        }
      end
    end
  end
  return res
end
local simples_depuis
simples_depuis = function(w, i, t)
  local x, y = XI[i], YI[i]
  local res = { }
  for _index_0 = 1, #DIRS do
    local d = DIRS[_index_0]
    local nx, ny = x + d[1], y + d[2]
    if dans(nx, ny) and w[idx(nx, ny)] == 0 then
      res[#res + 1] = idx(nx, ny)
    end
  end
  return res
end
local src_chars
src_chars = function(src)
  return concat((function()
    local _accum_0 = { }
    local _len_0 = 1
    for i = 1, 64 do
      _accum_0[_len_0] = (src[i] or "-")
      _len_0 = _len_0 + 1
    end
    return _accum_0
  end)())
end
local parse_src
parse_src = function(s)
  local res = { }
  for i = 1, #s do
    local c = s:sub(i, i)
    if c == "j" or c == "e" or c == "m" then
      res[i] = c
    end
  end
  return res
end
local parse_snapshot
parse_snapshot = function(ligne)
  local mots
  do
    local _accum_0 = { }
    local _len_0 = 1
    for m in ligne:gmatch("%S+") do
      _accum_0[_len_0] = m
      _len_0 = _len_0 + 1
    end
    mots = _accum_0
  end
  if not (mots[1] == "s") then
    return nil
  end
  local b
  do
    local _accum_0 = { }
    local _len_0 = 1
    for i = 1, 64 do
      _accum_0[_len_0] = tonumber(mots[i + 1])
      _len_0 = _len_0 + 1
    end
    b = _accum_0
  end
  local j = 66
  local r = tonumber(mots[j + 8] or 0)
  if not (r == 1) then
    r = 0
  end
  local o = {
    b = b,
    trait = tonumber(mots[j]),
    phase = tonumber(mots[j + 1]),
    pp = {
      tonumber(mots[j + 2]),
      tonumber(mots[j + 3])
    },
    demi = tonumber(mots[j + 4]),
    h1 = tonumber(mots[j + 5]),
    h2 = tonumber(mots[j + 6]),
    src = parse_src(mots[j + 7]),
    retire = r == 1
  }
  local raison = concat((function()
    local _accum_0 = { }
    local _len_0 = 1
    for k = j + 9, #mots do
      _accum_0[_len_0] = mots[k]
      _len_0 = _len_0 + 1
    end
    return _accum_0
  end)(), " ")
  o.raison = (raison ~= "" and raison ~= "-") and raison or nil
  return o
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
      retire = false,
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
  _with_0.importer = function(chaine)
    local o = _with_0.nouveau()
    do
      local _accum_0 = { }
      local _len_0 = 1
      for _ = 1, 64 do
        _accum_0[_len_0] = 0
        _len_0 = _len_0 + 1
      end
      o.b = _accum_0
    end
    o.src = { }
    o.pile = { }
    for ligne in chaine:gmatch("[^\n]+") do
      local cle = ligne:match("^%S+")
      if cle == "trait" then
        o.trait = tonumber(ligne:match("(%d+)"))
      elseif cle == "phase" then
        o.phase = tonumber(ligne:match("(%d+)"))
      elseif cle == "pp" then
        local a, b = ligne:match("(%d+)%s+(%d+)")
        o.pp = {
          tonumber(a),
          tonumber(b)
        }
      elseif cle == "demi" then
        o.demi_sans_capture = tonumber(ligne:match("(%-?%d+)"))
      elseif cle == "nul_apres" then
        o.nul_apres = tonumber(ligne:match("(%d+)"))
      elseif cle == "retire" then
        o.retire = (tonumber(ligne:match("(%d+)"))) == 1
      elseif cle == "raison" then
        local r = ligne:match("^raison%s+(.*)$")
        o.raison = (r ~= "-") and r or nil
      elseif cle == "b" then
        local mots
        do
          local _accum_0 = { }
          local _len_0 = 1
          for m in ligne:gmatch("%S+") do
            _accum_0[_len_0] = m
            _len_0 = _len_0 + 1
          end
          mots = _accum_0
        end
        for i = 1, 64 do
          o.b[i] = tonumber(mots[i + 1])
        end
      elseif cle == "src" then
        o.src = parse_src(ligne:match("src%s+(%S+)"))
      elseif cle == "s" then
        local s = parse_snapshot(ligne)
        if s then
          o.pile[#o.pile + 1] = s
        end
      end
    end
    o:recalculer_hachage()
    return o
  end
  _with_0.methodes = {
    calcul_hachage = function(self)
      local h1, h2 = 0, 0
      for i = 1, 64 do
        local v = self.b[i]
        if v ~= 0 then
          h1 = bxor(h1, ZB[i][v][1])
          h2 = bxor(h2, ZB[i][v][2])
          local a = self.src[i]
          if (v == 3 or v == 4) and (a == "m" or a == "j") then
            h1 = bxor(h1, ZB[i][5][1])
            h2 = bxor(h2, ZB[i][5][2])
          end
        end
      end
      if self.trait == 2 then
        h1 = bxor(h1, ZS[2][1][1])
        h2 = bxor(h2, ZS[2][1][2])
      end
      return h1, h2
    end,
    recalculer_hachage = function(self)
      self.h1, self.h2 = self:calcul_hachage()
    end,
    hachage_complet = function(self)
      return self:calcul_hachage()
    end,
    hachage = function(self)
      return self.h1, self.h2
    end,
    _xor_cle = function(self, i, v, a)
      if v == 0 then
        return 
      end
      local h1 = bxor(self.h1, ZB[i][v][1])
      local h2 = bxor(self.h2, ZB[i][v][2])
      if (v == 3 or v == 4) and (a == "m" or a == "j") then
        h1 = bxor(h1, ZB[i][5][1])
        h2 = bxor(h2, ZB[i][5][2])
      end
      self.h1, self.h2 = h1, h2
    end,
    _placer = function(self, i, v, a)
      self:_xor_cle(i, self.b[i], self.src[i])
      self.b[i] = v
      self.src[i] = a
      return self:_xor_cle(i, self.b[i], self.src[i])
    end,
    _changer_trait = function(self, n)
      local h1, h2 = self.h1, self.h2
      if self.trait == 2 then
        h1 = bxor(h1, ZS[2][1][1])
        h2 = bxor(h2, ZS[2][1][2])
      end
      if n == 2 then
        h1 = bxor(h1, ZS[2][1][1])
        h2 = bxor(h2, ZS[2][1][2])
      end
      self.h1, self.h2 = h1, h2
      self.trait = n
    end,
    exporter = function(self)
      local lignes = {
        "LATRUN 1",
        "trait " .. tostring(self.trait),
        "phase " .. tostring(self.phase),
        "pp " .. tostring(self.pp[1]) .. " " .. tostring(self.pp[2]),
        "demi " .. tostring(self.demi_sans_capture),
        "nul_apres " .. tostring(self.nul_apres),
        "retire " .. tostring(self.retire and 1 or 0),
        "raison " .. tostring(self.raison or '-'),
        "b " .. tostring(concat(self.b, ' ')),
        "src " .. tostring(src_chars(self.src)),
        "pile " .. tostring(#self.pile)
      }
      local _list_0 = self.pile
      for _index_0 = 1, #_list_0 do
        local s = _list_0[_index_0]
        lignes[#lignes + 1] = "s " .. tostring(concat(s.b, ' ')) .. " " .. tostring(s.trait) .. " " .. tostring(s.phase) .. " " .. tostring(s.pp[1]) .. " " .. tostring(s.pp[2]) .. " " .. tostring(s.demi) .. " " .. tostring(s.h1) .. " " .. tostring(s.h2) .. " " .. tostring(src_chars(s.src)) .. " " .. tostring(s.retire and 1 or 0) .. " " .. tostring(s.raison or '-')
      end
      return concat(lignes, "\n")
    end,
    liberer = function(self)
      local n = 0
      for i = 1, 64 do
        local _continue_0 = false
        repeat
          local v = self.b[i]
          if not (v == 3 or v == 4) then
            _continue_0 = true
            break
          end
          if self.src[i] == "j" then
            _continue_0 = true
            break
          end
          local couleur = v - 2
          if not encercle_dans(self.b, i, 3 - couleur) then
            self:_placer(i, couleur, nil)
            n = n + 1
          end
          _continue_0 = true
        until true
        if not _continue_0 then
          break
        end
      end
      return n
    end,
    marques_valides = function(self)
      local code = self.trait + 2
      local opp = 3 - self.trait
      local res = { }
      for i = 1, 64 do
        local _continue_0 = false
        repeat
          if not (self.b[i] == code) then
            _continue_0 = true
            break
          end
          local s = self.src[i]
          if s == "e" then
            _continue_0 = true
            break
          end
          if s == "j" or encercle_dans(self.b, i, opp) then
            res[#res + 1] = i
          end
          _continue_0 = true
        until true
        if not _continue_0 then
          break
        end
      end
      return res
    end,
    pieces_a_retirer = function(self)
      local res = { }
      local _list_0 = self:marques_valides()
      for _index_0 = 1, #_list_0 do
        local i = _list_0[_index_0]
        res[#res + 1] = {
          XI[i],
          YI[i]
        }
      end
      return res
    end,
    coups_existe = function(self)
      if self.phase == 1 then
        for i = 1, 64 do
          if self.b[i] == 0 then
            return true
          end
        end
        return false
      end
      local t = self.trait
      local code = t + 2
      local opp = 3 - t
      local nm = 0
      for i = 1, 64 do
        local _continue_0 = false
        repeat
          if not (self.b[i] == code) then
            _continue_0 = true
            break
          end
          local s = self.src[i]
          if s == "e" then
            _continue_0 = true
            break
          end
          if s == "j" or encercle_dans(self.b, i, opp) then
            nm = nm + 1
            if nm >= 2 and not self.retire then
              return true
            end
          end
          _continue_0 = true
        until true
        if not _continue_0 then
          break
        end
      end
      if nm >= 2 and not self.retire then
        return true
      end
      for i = 1, 64 do
        local _continue_0 = false
        repeat
          if not (self.b[i] == t) then
            _continue_0 = true
            break
          end
          local x, y = XI[i], YI[i]
          for _index_0 = 1, #DIRS do
            local _continue_1 = false
            repeat
              local d = DIRS[_index_0]
              local nx, ny = x + d[1], y + d[2]
              if not (dans(nx, ny)) then
                _continue_1 = true
                break
              end
              local j = idx(nx, ny)
              if self.b[j] == 0 then
                return true
              end
              if self.b[j] == t then
                local lx, ly = nx + d[1], ny + d[2]
                if dans(lx, ly) and self.b[idx(lx, ly)] == 0 then
                  return true
                end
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
      local t = self.trait
      local marques = self:marques_valides()
      if #marques >= 2 and not self.retire then
        for _index_0 = 1, #marques do
          local i = marques[_index_0]
          out[#out + 1] = {
            type = "retrait",
            x = XI[i],
            y = YI[i]
          }
        end
        return out
      end
      for i = 1, 64 do
        local _continue_0 = false
        repeat
          if not (self.b[i] == t) then
            _continue_0 = true
            break
          end
          local x, y = XI[i], YI[i]
          local depart = {
            x,
            y
          }
          for _index_0 = 1, #DIRS do
            local d = DIRS[_index_0]
            local nx, ny = x + d[1], y + d[2]
            if dans(nx, ny) then
              local dest = idx(nx, ny)
              if self.b[dest] == 0 then
                out[#out + 1] = {
                  type = "tour",
                  depart = {
                    depart[1],
                    depart[2]
                  },
                  chemin = {
                    {
                      XI[dest],
                      YI[dest]
                    }
                  }
                }
              end
            end
          end
          for _index_0 = 1, #DIRS do
            local d = DIRS[_index_0]
            local nx, ny = x + d[1], y + d[2]
            if dans(nx, ny) and self.b[idx(nx, ny)] == t then
              local lx, ly = nx + d[1], ny + d[2]
              if dans(lx, ly) then
                local dest = idx(lx, ly)
                if self.b[dest] == 0 then
                  local saute = idx(nx, ny)
                  out[#out + 1] = {
                    type = "tour",
                    depart = {
                      depart[1],
                      depart[2]
                    },
                    chemin = {
                      {
                        XI[dest],
                        YI[dest]
                      }
                    },
                    saute = {
                      XI[saute],
                      YI[saute]
                    }
                  }
                end
              end
            end
          end
          _continue_0 = true
        until true
        if not _continue_0 then
          break
        end
      end
      return out
    end,
    coups_tactiques = function(self)
      local res = { }
      if self.phase == 1 then
        return res
      end
      local _list_0 = self:coups()
      for _index_0 = 1, #_list_0 do
        local _continue_0 = false
        repeat
          local c = _list_0[_index_0]
          if c.type == "retrait" then
            res[#res + 1] = c
            _continue_0 = true
            break
          end
          local i = idx(c.depart[1], c.depart[2])
          local d = idx(c.chemin[#c.chemin][1], c.chemin[#c.chemin][2])
          local vi, vd = self.b[i], self.b[d]
          self.b[i] = 0
          self.b[d] = self.trait
          local marques = false
          local x, y = XI[d], YI[d]
          local opp = 3 - self.trait
          for _index_1 = 1, #DIRS do
            local _continue_1 = false
            repeat
              local e = DIRS[_index_1]
              local nx, ny = x + e[1], y + e[2]
              if not (dans(nx, ny)) then
                _continue_1 = true
                break
              end
              local v = idx(nx, ny)
              if self.b[v] == opp and encercle_dans(self.b, v, self.trait) then
                marques = true
              end
              _continue_1 = true
            until true
            if not _continue_1 then
              break
            end
          end
          self.b[i], self.b[d] = vi, vd
          if marques then
            res[#res + 1] = c
          end
          _continue_0 = true
        until true
        if not _continue_0 then
          break
        end
      end
      return res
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
        retire = self.retire,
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
        self:_placer(i, self.trait, nil)
        local _update_0 = self.trait
        self.pp[_update_0] = self.pp[_update_0] + 1
        if self.pp[1] == 20 and self.pp[2] == 20 then
          self.phase = 2
          self:_changer_trait(1)
        else
          self:_changer_trait(3 - self.trait)
        end
        return 
      end
      self:liberer()
      if coup.type == "retrait" then
        local i = idx(coup.x, coup.y)
        if self.b[i] ~= self.trait + 2 then
          error("retrait impossible en " .. tostring(coup.x) .. "," .. tostring(coup.y))
        end
        self:_placer(i, 0, nil)
        self.retire = true
        return 
      end
      local t = self.trait
      local opp = 3 - t
      for i = 1, 64 do
        if self.b[i] == opp + 2 and self.src[i] == "e" then
          self:_placer(i, self.b[i], "m")
        end
      end
      local capture = false
      local i = idx(coup.depart[1], coup.depart[2])
      local d = idx(coup.chemin[#coup.chemin][1], coup.chemin[#coup.chemin][2])
      if self.b[i] ~= t then
        error("depart " .. tostring(coup.depart[1]) .. "," .. tostring(coup.depart[2]) .. " invalide")
      end
      if d == i then
        error("coup nul")
      end
      local x, y = XI[i], YI[i]
      local nx, ny = XI[d], YI[d]
      local pas = abs(nx - x) + abs(ny - y)
      if pas == 1 then
        if not (self.b[d] == 0) then
          error("case d'arrivee occupee")
        end
      elseif pas == 2 then
        local mi = idx((x + nx) / 2, (y + ny) / 2)
        if not (self.b[mi] == t) then
          error("saut par-dessus " .. tostring(self.b[mi]) .. " illegal")
        end
        if not (self.b[d] == 0) then
          error("case d'arrivee occupee")
        end
      else
        error("deplacement de " .. tostring(pas) .. " cases illegal")
      end
      self:_placer(i, 0, nil)
      self:_placer(d, t, nil)
      local cands = {
        d
      }
      for _index_0 = 1, #DIRS do
        local e = DIRS[_index_0]
        nx, ny = XI[d] + e[1], YI[d] + e[2]
        if dans(nx, ny) then
          cands[#cands + 1] = idx(nx, ny)
        end
      end
      for _index_0 = 1, #cands do
        local c = cands[_index_0]
        if self.b[c] == opp and encercle_dans(self.b, c, t) then
          self:_placer(c, opp + 2, "e")
          capture = true
        end
      end
      self:liberer()
      self:_changer_trait(opp)
      self.retire = false
      local marques = self:marques_valides()
      if #marques == 1 then
        local c = marques[1]
        self:_placer(c, 0, nil)
        capture = true
        self.retire = true
      end
      self.demi_sans_capture = capture and 0 or (self.demi_sans_capture + 1)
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
      self.retire = s.retire or false
      self.raison = s.raison
    end,
    fin = function(self)
      self.raison = nil
      if self.phase ~= 2 then
        return nil
      end
      local t = self.trait
      local opp = 3 - t
      local nt, no = 0, 0
      for i = 1, 64 do
        local v = self.b[i]
        if v == t then
          nt = nt + 1
        elseif v == opp then
          no = no + 1
        end
      end
      if nt <= 1 or no <= 1 then
        self.raison = "une seule piece"
        return self:_resultat(nt, no)
      end
      if not self:coups_existe() then
        self.raison = "aucun coup"
        return self:_resultat(nt, no)
      end
      if self.demi_sans_capture >= self.nul_apres then
        self.raison = "nul"
        return 0
      end
      return nil
    end,
    _resultat = function(self, nt, no)
      if nt > no then
        return MAT
      elseif nt < no then
        return -MAT
      else
        return 0
      end
    end,
    vainqueur = function(self)
      local f = self:fin()
      if f == nil then
        return nil
      end
      if f == 0 then
        return "nul"
      elseif f > 0 then
        return self.trait
      else
        return 3 - self.trait
      end
    end,
    raison_fin = function(self)
      self:fin()
      return self.raison
    end,
    evaluer = function(self)
      local t = self.trait
      local opp = 3 - t
      if self.phase == 1 then
        local s = 0
        for i = 1, 64 do
          local v = self.b[i]
          if v == t then
            s = s + (10 + bonus_centre(i))
          elseif v == opp then
            s = s - (10 + bonus_centre(i))
          end
        end
        return s
      end
      local s = 0
      for i = 1, 64 do
        local v = self.b[i]
        if v == t then
          s = s + 100
        elseif v == opp then
          s = s - 100
        elseif v == t + 2 then
          s = s + (encercle_dans(self.b, i, opp) and 130 or 30)
        elseif v == opp + 2 then
          s = s - (encercle_dans(self.b, i, t) and 130 or 30)
        end
      end
      return s + 3 * (self:mobilite(t) - self:mobilite(opp))
    end,
    mobilite = function(self, couleur)
      local n = 0
      for i = 1, 64 do
        local _continue_0 = false
        repeat
          if not (self.b[i] == couleur) then
            _continue_0 = true
            break
          end
          n = n + #simples_depuis(self.b, i, couleur)
          n = n + #sauts_depuis(self.b, i, couleur)
          _continue_0 = true
        until true
        if not _continue_0 then
          break
        end
      end
      return n
    end,
    valeur = function(self, coup)
      if coup.type == "placement" then
        return bonus_centre(idx(coup.x, coup.y))
      end
      if coup.type == "retrait" then
        return 50 + bonus_centre(idx(coup.x, coup.y))
      end
      local i = idx(coup.depart[1], coup.depart[2])
      local d = idx(coup.chemin[#coup.chemin][1], coup.chemin[#coup.chemin][2])
      local t = self.trait
      local opp = 3 - t
      local vi, vd = self.b[i], self.b[d]
      self.b[i] = 0
      self.b[d] = t
      local n = 0
      local x, y = XI[d], YI[d]
      for _index_0 = 1, #DIRS do
        local _continue_0 = false
        repeat
          local e = DIRS[_index_0]
          local nx, ny = x + e[1], y + e[2]
          if not (dans(nx, ny)) then
            _continue_0 = true
            break
          end
          local v = idx(nx, ny)
          if self.b[v] == opp and encercle_dans(self.b, v, t) then
            n = n + 1
          end
          _continue_0 = true
        until true
        if not _continue_0 then
          break
        end
      end
      self.b[i], self.b[d] = vi, vd
      return 100 * n + bonus_centre(d)
    end,
    ordre = function(self, coup)
      return self:valeur(coup)
    end,
    vers_clics = function(self, coup)
      if coup.type == "placement" or coup.type == "retrait" then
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
