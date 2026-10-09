local bxor
bxor = require("bit").bxor
local abs, min, max
do
  local _obj_0 = math
  abs, min, max = _obj_0.abs, _obj_0.min, _obj_0.max
end
local insert, remove, sort, concat
do
  local _obj_0 = table
  insert, remove, sort, concat = _obj_0.insert, _obj_0.remove, _obj_0.sort, _obj_0.concat
end
local Zobrist = require("zobrist")
local MAT = 1000000
local OFF_REG = {
  rond = {
    {
      -1,
      -1
    },
    {
      -1,
      1
    },
    {
      1,
      -1
    },
    {
      1,
      1
    }
  },
  triangle = {
    {
      0,
      -2
    },
    {
      0,
      2
    },
    {
      -2,
      0
    },
    {
      2,
      0
    }
  },
  carre = {
    {
      0,
      -3
    },
    {
      0,
      3
    },
    {
      -3,
      0
    },
    {
      3,
      0
    }
  }
}
local OFF_IRR = {
  rond = { },
  triangle = {
    {
      -1,
      -2
    },
    {
      1,
      -2
    },
    {
      -2,
      -1
    },
    {
      2,
      -1
    },
    {
      -2,
      1
    },
    {
      2,
      1
    },
    {
      -1,
      2
    },
    {
      1,
      2
    }
  },
  carre = {
    {
      -1,
      -3
    },
    {
      1,
      -3
    },
    {
      -3,
      -1
    },
    {
      3,
      -1
    },
    {
      -3,
      1
    },
    {
      3,
      1
    },
    {
      -1,
      3
    },
    {
      1,
      3
    }
  }
}
local DIRS8 = {
  {
    0,
    -1
  },
  {
    0,
    1
  },
  {
    -1,
    0
  },
  {
    1,
    0
  },
  {
    -1,
    -1
  },
  {
    -1,
    1
  },
  {
    1,
    -1
  },
  {
    1,
    1
  }
}
local signe
signe = function(n)
  return n > 0 and 1 or (n < 0 and -1 or 0)
end
local offsets_piece
offsets_piece = function(p)
  if not (p.forme == "pyramide") then
    return OFF_REG[p.forme], OFF_IRR[p.forme]
  end
  local reg, irr = { }, { }
  local _list_0 = p.etages
  for _index_0 = 1, #_list_0 do
    local e = _list_0[_index_0]
    local _list_1 = OFF_REG[e.forme]
    for _index_1 = 1, #_list_1 do
      local o = _list_1[_index_1]
      insert(reg, o)
    end
    local _list_2 = OFF_IRR[e.forme]
    for _index_1 = 1, #_list_2 do
      local o = _list_2[_index_1]
      insert(irr, o)
    end
  end
  return reg, irr
end
local valeur_piece
valeur_piece = function(p)
  if not (p.forme == "pyramide") then
    return p.valeur
  end
  local s = 0
  local _list_0 = p.etages
  for _index_0 = 1, #_list_0 do
    local e = _list_0[_index_0]
    s = s + e.valeur
  end
  return s
end
local cle_piece
cle_piece = function(p)
  if p.forme == "pyramide" then
    local cs
    do
      local _accum_0 = { }
      local _len_0 = 1
      local _list_0 = p.etages
      for _index_0 = 1, #_list_0 do
        local e = _list_0[_index_0]
        _accum_0[_len_0] = tostring(e.forme) .. tostring(e.valeur)
        _len_0 = _len_0 + 1
      end
      cs = _accum_0
    end
    sort(cs)
    return (tostring(p.couleur) .. "P:") .. concat(cs, "|")
  else
    return tostring(p.couleur) .. ":" .. tostring(p.forme) .. ":" .. tostring(p.valeur)
  end
end
local est_puissance
est_puissance = function(x, y)
  local mn = min(x, y)
  local mx = max(x, y)
  if mn <= 0 then
    return false
  end
  if mn == 1 then
    return true
  end
  local t = mn
  while t < mx do
    t = t * mn
  end
  return t == mx
end
local attaque_simple
attaque_simple = function(a, dxu, dyu, v)
  local atteint = false
  local _list_0 = OFF_REG[a.forme]
  for _index_0 = 1, #_list_0 do
    local o = _list_0[_index_0]
    if o[1] == dxu and o[2] == dyu then
      atteint = true
    end
  end
  if atteint and a.valeur == v.valeur then
    return true
  end
  local ax, ay = abs(dxu), abs(dyu)
  local d
  if ax == 0 then
    d = ay - 1
  elseif (ay == 0 or ay == ax) then
    d = ax - 1
  else
    d = false
  end
  if d and d >= 1 then
    if d * min(a.valeur, v.valeur) == max(a.valeur, v.valeur) then
      return true
    end
  end
  if atteint and est_puissance(a.valeur, v.valeur) then
    return true
  end
  return false
end
local attaque
attaque = function(a, dxu, dyu, v)
  if a.couleur == v.couleur then
    return false
  end
  if a.forme == "pyramide" then
    local _list_0 = a.etages
    for _index_0 = 1, #_list_0 do
      local e = _list_0[_index_0]
      if attaque(e, dxu, dyu, v) then
        return true
      end
    end
    return false
  end
  if v.forme == "pyramide" then
    local _list_0 = v.etages
    for _index_0 = 1, #_list_0 do
      local e = _list_0[_index_0]
      if attaque_simple(a, dxu, dyu, e) then
        return true
      end
    end
    return false
  end
  return attaque_simple(a, dxu, dyu, v)
end
local piece_depuis_module
piece_depuis_module = function(p)
  local couleur = p.couleur == "noir" and 1 or 2
  if p.forme == "pyramide" then
    local etages
    do
      local _accum_0 = { }
      local _len_0 = 1
      local _list_0 = p.etages
      for _index_0 = 1, #_list_0 do
        local e = _list_0[_index_0]
        _accum_0[_len_0] = {
          forme = e.forme,
          couleur = couleur,
          valeur = tonumber(e:get_valeur())
        }
        _len_0 = _len_0 + 1
      end
      etages = _accum_0
    end
    return {
      forme = "pyramide",
      couleur = couleur,
      valeur = tonumber(p:get_valeur()),
      etages = etages
    }
  else
    return {
      forme = p.forme,
      couleur = couleur,
      valeur = tonumber(p:get_valeur())
    }
  end
end
local etat_vide
etat_vide = function(cols, rows)
  local j = {
    cols = cols,
    rows = rows,
    c = { },
    trait = 1,
    pile = { },
    h1 = 0,
    h2 = 0,
    ids = { },
    ids_n = 0
  }
  for y = 1, rows do
    j.c[y] = { }
  end
  return j
end
local Z = Zobrist.table(128, 512)
do
  local _with_0 = { }
  _with_0.depuis_jeu = function(rith)
    local j = etat_vide(rith.cols, rith.rows)
    j.trait = rith.joueur_actuel == "noir" and 1 or 2
    for y = 1, j.rows do
      for x = 1, j.cols do
        local p = rith.plateau[y][x]
        if p then
          j.c[y][x] = piece_depuis_module(p)
        end
      end
    end
    setmetatable(j, {
      __index = _with_0.methodes
    })
    j:recalculer_hachage()
    return j
  end
  _with_0.vide = function()
    local j = etat_vide(8, 16)
    setmetatable(j, {
      __index = _with_0.methodes
    })
    return j
  end
  _with_0.methodes = {
    recalculer_hachage = function(self)
      self.h1, self.h2 = 0, 0
      for y = 1, self.rows do
        for x = 1, self.cols do
          local p = self.c[y][x]
          if p then
            self:ajouter_hash(p, x, y)
          end
        end
      end
    end,
    ajouter_hash = function(self, p, x, y)
      local i = self:id_piece(p)
      local idx = (y - 1) * self.cols + x
      self.h1 = bxor(self.h1, Z[idx][i][1])
      self.h2 = bxor(self.h2, Z[idx][i][2])
    end,
    retirer_hash = function(self, p, x, y)
      return self:ajouter_hash(p, x, y)
    end,
    id_piece = function(self, p)
      local k = cle_piece(p)
      local i = self.ids[k]
      if not (i) then
        self.ids_n = self.ids_n + 1
        i = self.ids_n
        self.ids[k] = i
      end
      return i
    end,
    hachage = function(self)
      return self.h1, self.h2
    end,
    dans = function(self, x, y)
      return x >= 1 and x <= self.cols and y >= 1 and y <= self.rows
    end,
    case_vide = function(self, x, y)
      return self:dans(x, y) and not self.c[y][x]
    end,
    chemin_libre = function(self, x1, y1, x2, y2)
      local dx = signe(x2 - x1)
      local dy = signe(y2 - y1)
      local x, y = x1 + dx, y1 + dy
      while x ~= x2 or y ~= y2 do
        if self:dans(x, y) and self.c[y][x] then
          return false
        end
        x, y = x + dx, y + dy
      end
      return true
    end,
    destinations_piece = function(self, x, y)
      local p = self.c[y][x]
      if not (p) then
        return { }
      end
      local reg, irr = offsets_piece(p)
      local vus, res = { }, { }
      for _index_0 = 1, #reg do
        local o = reg[_index_0]
        local nx, ny = x + o[1], y + o[2]
        local k = tostring(nx) .. "," .. tostring(ny)
        if self:case_vide(nx, ny) and self:chemin_libre(x, y, nx, ny) and not vus[k] then
          vus[k] = true
          insert(res, {
            nx,
            ny
          })
        end
      end
      for _index_0 = 1, #irr do
        local o = irr[_index_0]
        local nx, ny = x + o[1], y + o[2]
        local k = tostring(nx) .. "," .. tostring(ny)
        if self:case_vide(nx, ny) and not vus[k] then
          vus[k] = true
          insert(res, {
            nx,
            ny
          })
        end
      end
      return res
    end,
    victimes_pour = function(self, x, y)
      local a = self.c[y][x]
      if not (a) then
        return { }
      end
      local res, vus = { }, { }
      for _index_0 = 1, #DIRS8 do
        local d = DIRS8[_index_0]
        local nx, ny = x, y
        while true do
          nx, ny = nx + d[1], ny + d[2]
          if not (self:dans(nx, ny)) then
            break
          end
          local v = self.c[ny][nx]
          if v and attaque(a, nx - x, ny - y, v) then
            local k = tostring(nx) .. "," .. tostring(ny)
            if not (vus[k]) then
              vus[k] = true
              insert(res, {
                nx,
                ny
              })
            end
          end
          if d[1] ~= 0 and d[2] ~= 0 then
            break
          end
        end
      end
      return res
    end,
    coups = function(self)
      local res = { }
      for y = 1, self.rows do
        for x = 1, self.cols do
          local p = self.c[y][x]
          if p and p.couleur == self.trait then
            local _list_0 = self:destinations_piece(x, y)
            for _index_0 = 1, #_list_0 do
              local d = _list_0[_index_0]
              local nx, ny = d[1], d[2]
              self.c[y][x] = nil
              self.c[ny][nx] = p
              local victimes = self:victimes_pour(nx, ny)
              self.c[ny][nx] = nil
              self.c[y][x] = p
              insert(res, {
                depart = {
                  x,
                  y
                },
                arrivee = {
                  nx,
                  ny
                },
                victimes = victimes
              })
            end
          end
        end
      end
      return res
    end,
    jouer = function(self, coup)
      local y0, x0 = coup.depart[2], coup.depart[1]
      local y1, x1 = coup.arrivee[2], coup.arrivee[1]
      local p = self.c[y0][x0]
      local e = {
        coup = coup,
        piece = p,
        capturees = { },
        h1 = self.h1,
        h2 = self.h2
      }
      insert(self.pile, e)
      self:retirer_hash(p, x0, y0)
      self.c[y0][x0] = nil
      self.c[y1][x1] = p
      self:ajouter_hash(p, x1, y1)
      local _list_0 = coup.victimes
      for _index_0 = 1, #_list_0 do
        local vpos = _list_0[_index_0]
        local vx, vy = vpos[1], vpos[2]
        local v = self.c[vy][vx]
        if v then
          self:retirer_hash(v, vx, vy)
          self.c[vy][vx] = nil
          insert(e.capturees, {
            pos = vpos,
            piece = v
          })
        end
      end
      self.trait = 3 - self.trait
    end,
    annuler = function(self)
      local e = remove(self.pile)
      if not (e) then
        return 
      end
      local _list_0 = e.capturees
      for _index_0 = 1, #_list_0 do
        local cap = _list_0[_index_0]
        self.c[cap.pos[2]][cap.pos[1]] = cap.piece
      end
      local y1, x1 = e.coup.arrivee[2], e.coup.arrivee[1]
      local y0, x0 = e.coup.depart[2], e.coup.depart[1]
      self.c[y1][x1] = nil
      self.c[y0][x0] = e.piece
      self.h1, self.h2 = e.h1, e.h2
      self.trait = 3 - self.trait
    end,
    fin = function(self)
      local mine, theirs, total = 0, 0, 0
      for y = 1, self.rows do
        for x = 1, self.cols do
          local p = self.c[y][x]
          if p then
            total = total + 1
            if p.forme == "pyramide" then
              if p.couleur == self.trait then
                mine = mine + 1
              else
                theirs = theirs + 1
              end
            end
          end
        end
      end
      if theirs == 0 and mine > 0 then
        return MAT
      end
      if theirs == 0 and mine == 0 then
        return 0
      end
      if mine == 0 then
        return -MAT
      end
      if total == 0 then
        return -MAT
      end
      return nil
    end,
    pseudo_mobilite = function(self, couleur)
      local n = 0
      for y = 1, self.rows do
        for x = 1, self.cols do
          local p = self.c[y][x]
          if p and p.couleur == couleur then
            local reg, irr = offsets_piece(p)
            local vus = { }
            for _index_0 = 1, #reg do
              local o = reg[_index_0]
              local nx, ny = x + o[1], y + o[2]
              local k = tostring(nx) .. "," .. tostring(ny)
              if self:case_vide(nx, ny) and not vus[k] then
                vus[k] = true
                n = n + 1
              end
            end
            for _index_0 = 1, #irr do
              local o = irr[_index_0]
              local nx, ny = x + o[1], y + o[2]
              local k = tostring(nx) .. "," .. tostring(ny)
              if self:case_vide(nx, ny) and not vus[k] then
                vus[k] = true
                n = n + 1
              end
            end
          end
        end
      end
      return n
    end,
    evaluer = function(self)
      local diff, avance = 0, 0
      for y = 1, self.rows do
        for x = 1, self.cols do
          local p = self.c[y][x]
          if p then
            local v = valeur_piece(p)
            local prog
            if p.couleur == 1 then
              prog = self.rows - y
            else
              prog = y - 1
            end
            if p.couleur == self.trait then
              diff = diff + v
              avance = avance + prog
            else
              diff = diff - v
              avance = avance - prog
            end
          end
        end
      end
      local mob = (self:pseudo_mobilite(self.trait)) - (self:pseudo_mobilite((3 - self.trait)))
      return diff + 2 * mob + avance
    end,
    ordre = function(self, coup)
      local s = 0
      local _list_0 = coup.victimes
      for _index_0 = 1, #_list_0 do
        local vpos = _list_0[_index_0]
        local v = self.c[vpos[2]][vpos[1]]
        s = s + (1000 + (v and valeur_piece(v) or 0))
      end
      return s
    end,
    vers_actions = function(self, coup)
      local actions = {
        {
          type = "deplacer",
          depart = coup.depart,
          arrivee = coup.arrivee
        }
      }
      local _list_0 = coup.victimes
      for _index_0 = 1, #_list_0 do
        local vpos = _list_0[_index_0]
        insert(actions, {
          type = "capturer",
          pos = vpos
        })
      end
      return actions
    end,
    placer = function(self, forme, couleur, valeur, x, y)
      self.c[y][x] = {
        forme = forme,
        couleur = couleur,
        valeur = valeur
      }
      return self:recalculer_hachage()
    end,
    placer_pyramide = function(self, couleur, x, y, etages)
      self.c[y][x] = {
        forme = "pyramide",
        couleur = couleur,
        etages = (function()
          local _accum_0 = { }
          local _len_0 = 1
          for _index_0 = 1, #etages do
            local e = etages[_index_0]
            _accum_0[_len_0] = {
              forme = e.forme,
              couleur = couleur,
              valeur = e.valeur
            }
            _len_0 = _len_0 + 1
          end
          return _accum_0
        end)()
      }
      return self:recalculer_hachage()
    end
  }
  return _with_0
end
