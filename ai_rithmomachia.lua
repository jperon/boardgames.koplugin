local bxor
bxor = require("bit").bxor
local abs, max, min
do
  local _obj_0 = math
  abs, max, min = _obj_0.abs, _obj_0.max, _obj_0.min
end
local insert, remove, sort, concat
do
  local _obj_0 = table
  insert, remove, sort, concat = _obj_0.insert, _obj_0.remove, _obj_0.sort, _obj_0.concat
end
local Zobrist = require("zobrist")
local BLANC = 1
local NOIR = 2
local MAT = 1000000
local COLS = 8
local ROWS = 16
local NCASES = COLS * ROWS
local DISPOSITION = {
  {
    "BC25",
    "BC81",
    "",
    "",
    "",
    "",
    "BC169",
    "BC289"
  },
  {
    "BC15",
    "BC45",
    "BT25",
    "BT20",
    "BT42",
    "BT49",
    "BP",
    "BC153"
  },
  {
    "BT9",
    "BT6",
    "BR4",
    "BR16",
    "BR36",
    "BR64",
    "BT72",
    "BT81"
  },
  {
    "",
    "BR2",
    "BR4",
    "BR6",
    "BR8",
    "",
    "",
    ""
  },
  {
    "",
    "",
    "",
    "",
    "",
    "",
    "",
    ""
  },
  {
    "",
    "",
    "",
    "",
    "",
    "",
    "",
    ""
  },
  {
    "",
    "",
    "",
    "",
    "",
    "",
    "",
    ""
  },
  {
    "",
    "",
    "",
    "",
    "",
    "",
    "",
    ""
  },
  {
    "",
    "",
    "",
    "",
    "",
    "",
    "",
    ""
  },
  {
    "",
    "",
    "",
    "",
    "",
    "",
    "",
    ""
  },
  {
    "",
    "",
    "",
    "",
    "",
    "",
    "",
    ""
  },
  {
    "",
    "",
    "",
    "",
    "",
    "",
    "",
    ""
  },
  {
    "",
    "",
    "NR9",
    "NR7",
    "NR5",
    "NR3",
    "",
    ""
  },
  {
    "NT100",
    "NT90",
    "NR81",
    "NR49",
    "NR25",
    "NR9",
    "NT12",
    "NT16"
  },
  {
    "NP",
    "NC120",
    "NT64",
    "NT56",
    "NT30",
    "NT36",
    "NC66",
    "NC28"
  },
  {
    "NC361",
    "NC225",
    "",
    "",
    "",
    "",
    "NC121",
    "NC49"
  }
}
local PYRAMIDE_BLANCHE = {
  "BR16",
  "BT25",
  "BT36",
  "BC49",
  "BC64"
}
local PYRAMIDE_NOIRE = {
  "NR1",
  "NR4",
  "NT9",
  "NT16",
  "NC25",
  "NC36"
}
local FORME_LETTRE = {
  carre = "C",
  triangle = "T",
  rond = "R",
  pyramide = "P"
}
local LETTRE_FORME = {
  C = "carre",
  T = "triangle",
  R = "rond",
  P = "pyramide"
}
local REG = {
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
local IRR = {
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
local CASES_RETOUR = {
  [BLANC] = {
    {
      3,
      7
    },
    {
      4,
      7
    },
    {
      5,
      7
    },
    {
      6,
      7
    },
    {
      3,
      8
    },
    {
      4,
      8
    },
    {
      5,
      8
    },
    {
      6,
      8
    }
  },
  [NOIR] = {
    {
      3,
      9
    },
    {
      4,
      9
    },
    {
      5,
      9
    },
    {
      6,
      9
    },
    {
      3,
      10
    },
    {
      4,
      10
    },
    {
      5,
      10
    },
    {
      6,
      10
    }
  }
}
local Z = Zobrist.table(NCASES, 1024)
local ZRES = Zobrist.table(2, 1024)
local ZT = Zobrist.table(1, 2)[1]
local XI = { }
local YI = { }
for i = 1, NCASES do
  XI[i] = ((i - 1) % COLS) + 1
  YI[i] = (i - 1 - (i - 1) % COLS) / COLS + 1
end
local idx
idx = function(x, y)
  return (y - 1) * COLS + x
end
local dans
dans = function(x, y)
  return x >= 1 and x <= COLS and y >= 1 and y <= ROWS
end
local signe
signe = function(n)
  return n > 0 and 1 or (n < 0 and -1 or 0)
end
local IDS = { }
local IDS_N = 0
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
        _accum_0[_len_0] = tostring(FORME_LETTRE[e.forme]) .. tostring(e.valeur)
        _len_0 = _len_0 + 1
      end
      cs = _accum_0
    end
    sort(cs)
    return (tostring(p.couleur) .. "P/") .. concat(cs, "+")
  else
    return tostring(p.couleur) .. tostring(FORME_LETTRE[p.forme]) .. tostring(p.valeur)
  end
end
local id_piece
id_piece = function(p)
  local k = cle_piece(p)
  local i = IDS[k]
  if not (i) then
    IDS_N = IDS_N + 1
    i = IDS_N
    IDS[k] = i
    if i > 1024 then
      error("Zobrist sature (" .. tostring(i) .. ")")
    end
  end
  return i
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
local unites
unites = function(p)
  if not (p.forme == "pyramide") then
    return {
      {
        forme = p.forme,
        valeur = p.valeur
      }
    }
  end
  local _accum_0 = { }
  local _len_0 = 1
  local _list_0 = p.etages
  for _index_0 = 1, #_list_0 do
    local e = _list_0[_index_0]
    _accum_0[_len_0] = {
      forme = e.forme,
      valeur = e.valeur
    }
    _len_0 = _len_0 + 1
  end
  return _accum_0
end
local parse_code
parse_code = function(code)
  local coul = code:sub(1, 1) == "B" and BLANC or NOIR
  local forme = LETTRE_FORME[code:sub(2, 2)]
  return {
    forme = forme,
    couleur = coul,
    valeur = tonumber(code:sub(3))
  }
end
local creer_pyramide
creer_pyramide = function(coul, codes)
  return {
    forme = "pyramide",
    couleur = coul,
    etages = (function()
      local _accum_0 = { }
      local _len_0 = 1
      for _index_0 = 1, #codes do
        local c = codes[_index_0]
        _accum_0[_len_0] = parse_code(c)
        _len_0 = _len_0 + 1
      end
      return _accum_0
    end)()
  }
end
local chemin_libre
chemin_libre = function(c, x0, y0, x1, y1)
  local dx = signe(x1 - x0)
  local dy = signe(y1 - y0)
  local x, y = x0 + dx, y0 + dy
  while x ~= x1 or y ~= y1 do
    if c[idx(x, y)] then
      return false
    end
    x = x + dx
    y = y + dy
  end
  return true
end
local atteint_regulier
atteint_regulier = function(c, x0, y0, forme, x1, y1)
  local _list_0 = REG[forme]
  for _index_0 = 1, #_list_0 do
    local o = _list_0[_index_0]
    if x0 + o[1] == x1 and y0 + o[2] == y1 then
      return chemin_libre(c, x0, y0, x1, y1)
    end
  end
  return false
end
local distance_alignee
distance_alignee = function(c, x0, y0, x1, y1)
  local dx = x1 - x0
  local dy = y1 - y0
  if dx == 0 and dy == 0 then
    return nil
  end
  if not (dx == 0 or dy == 0 or abs(dx) == abs(dy)) then
    return nil
  end
  local sx = signe(dx)
  local sy = signe(dy)
  local x, y = x0 + sx, y0 + sy
  local n = 0
  while x ~= x1 or y ~= y1 do
    if c[idx(x, y)] then
      return nil
    end
    n = n + 1
    x = x + sx
    y = y + sy
  end
  return n
end
local est_puissance_relation
est_puissance_relation = function(a, b, d)
  if a <= 1 or b <= 1 then
    return false
  end
  local p = a
  local k = 1
  while k < d do
    p = p * a
    k = k + 1
  end
  if p == b then
    return true
  end
  local q = b
  k = 1
  while k < d do
    q = q * b
    k = k + 1
  end
  return q == a
end
local progression_valide
progression_valide = function(a, b, cc)
  if 2 * b == a + cc or 2 * a == b + cc or 2 * cc == a + b then
    return true
  end
  if b * b == a * cc or a * a == b * cc or cc * cc == a * b then
    return true
  end
  if 2 * a * cc == b * (a + cc) then
    return true
  end
  if 2 * a * b == cc * (a + b) then
    return true
  end
  if 2 * b * cc == a * (b + cc) then
    return true
  end
  return false
end
local valide_paire
valide_paire = function(a, b, vval)
  if vval == a + b or vval == abs(a - b) or vval == a * b then
    return true
  end
  if b ~= 0 and a % b == 0 and a / b == vval then
    return true
  end
  if a ~= 0 and b % a == 0 and b / a == vval then
    return true
  end
  return progression_valide(a, b, vval)
end
local attaque_unite
attaque_unite = function(c, x0, y0, aforme, aval, x1, y1, vval)
  if aval == vval and atteint_regulier(c, x0, y0, aforme, x1, y1) then
    return true
  end
  local d = distance_alignee(c, x0, y0, x1, y1)
  if d and d >= 1 then
    if aval * d == vval or vval * d == aval then
      return true
    end
    if est_puissance_relation(aval, vval, d) then
      return true
    end
  end
  return false
end
local attaque_paire
attaque_paire = function(c, u, q, x1, y1, vval)
  if not (atteint_regulier(c, u.x, u.y, u.forme, x1, y1)) then
    return false
  end
  if not (atteint_regulier(c, q.x, q.y, q.forme, x1, y1)) then
    return false
  end
  return valide_paire(u.valeur, q.valeur, vval)
end
local victime_capturable
victime_capturable = function(c, units_m, allies, vx, vy, vval)
  for _index_0 = 1, #units_m do
    local u = units_m[_index_0]
    if attaque_unite(c, u.x, u.y, u.forme, u.valeur, vx, vy, vval) then
      return true
    end
    for _index_1 = 1, #allies do
      local q = allies[_index_1]
      if attaque_paire(c, u, q, vx, vy, vval) then
        return true
      end
    end
  end
  return false
end
local combinaisons
combinaisons = function(choix, k, courant, res)
  if k > #choix then
    do
      local _accum_0 = { }
      local _len_0 = 1
      for _index_0 = 1, #courant do
        local x = courant[_index_0]
        _accum_0[_len_0] = x
        _len_0 = _len_0 + 1
      end
      res[#res + 1] = _accum_0
    end
    return 
  end
  local _list_0 = choix[k]
  for _index_0 = 1, #_list_0 do
    local opt = _list_0[_index_0]
    courant[#courant + 1] = opt
    combinaisons(choix, k + 1, courant, res)
    courant[#courant] = nil
  end
end
local resolutions_capture
resolutions_capture = function(c, mx, my, piece, ennemis, allies)
  local units_m
  do
    local _accum_0 = { }
    local _len_0 = 1
    local _list_0 = unites(piece)
    for _index_0 = 1, #_list_0 do
      local u = _list_0[_index_0]
      _accum_0[_len_0] = {
        forme = u.forme,
        valeur = u.valeur,
        x = mx,
        y = my
      }
      _len_0 = _len_0 + 1
    end
    units_m = _accum_0
  end
  local choix = { }
  for _index_0 = 1, #ennemis do
    local en = ennemis[_index_0]
    local v = en.p
    local vx, vy = en.x, en.y
    local opts = { }
    if v.forme == "pyramide" then
      if victime_capturable(c, units_m, allies, vx, vy, valeur_piece(v)) then
        opts[#opts + 1] = {
          pos = {
            vx,
            vy
          },
          etage = nil
        }
      end
      for k, e in ipairs(v.etages) do
        if victime_capturable(c, units_m, allies, vx, vy, e.valeur) then
          opts[#opts + 1] = {
            pos = {
              vx,
              vy
            },
            etage = k
          }
        end
      end
    else
      if victime_capturable(c, units_m, allies, vx, vy, v.valeur) then
        opts[#opts + 1] = {
          pos = {
            vx,
            vy
          },
          etage = nil
        }
      end
    end
    if #opts > 0 then
      choix[#choix + 1] = opts
    end
  end
  local combos = { }
  combinaisons(choix, 1, { }, combos)
  return combos
end
local destinations_piece
destinations_piece = function(c, x, y, piece)
  local res = { }
  local vus = { }
  local _list_0 = unites(piece)
  for _index_0 = 1, #_list_0 do
    local u = _list_0[_index_0]
    local _list_1 = REG[u.forme]
    for _index_1 = 1, #_list_1 do
      local o = _list_1[_index_1]
      local nx = x + o[1]
      local ny = y + o[2]
      local i = idx(nx, ny)
      if dans(nx, ny) and not c[i] and not vus[i] and chemin_libre(c, x, y, nx, ny) then
        vus[i] = true
        res[#res + 1] = {
          nx,
          ny,
          regulier = true
        }
      end
    end
  end
  local _list_1 = unites(piece)
  for _index_0 = 1, #_list_1 do
    local u = _list_1[_index_0]
    local _list_2 = IRR[u.forme]
    for _index_1 = 1, #_list_2 do
      local o = _list_2[_index_1]
      local nx = x + o[1]
      local ny = y + o[2]
      local i = idx(nx, ny)
      if dans(nx, ny) and not c[i] and not vus[i] then
        vus[i] = true
        res[#res + 1] = {
          nx,
          ny,
          regulier = false
        }
      end
    end
  end
  return res
end
local mouvements_piece
mouvements_piece = function(c, x, y, piece, ennemis, allies)
  local res = { }
  local i0 = idx(x, y)
  local _list_0 = destinations_piece(c, x, y, piece)
  for _index_0 = 1, #_list_0 do
    local d = _list_0[_index_0]
    if d.regulier then
      local i1 = idx(d[1], d[2])
      c[i0] = nil
      c[i1] = piece
      local combos = resolutions_capture(c, d[1], d[2], piece, ennemis, allies)
      c[i1] = nil
      c[i0] = piece
      for _index_1 = 1, #combos do
        local combo = combos[_index_1]
        res[#res + 1] = {
          type = "mouvement",
          depart = {
            x,
            y
          },
          arrivee = {
            d[1],
            d[2]
          },
          victimes = combo,
          choix = { }
        }
      end
    else
      res[#res + 1] = {
        type = "mouvement",
        depart = {
          x,
          y
        },
        arrivee = {
          d[1],
          d[2]
        },
        victimes = { },
        choix = { }
      }
    end
  end
  return res
end
local etat_vide
etat_vide = function()
  return {
    cols = COLS,
    rows = ROWS,
    c = { },
    trait = NOIR,
    pile = { },
    h1 = 0,
    h2 = 0,
    reserve = {
      [BLANC] = { },
      [NOIR] = { }
    },
    victoires = { },
    nul_apres = 100
  }
end
do
  local _with_0 = { }
  _with_0.MAT = MAT
  _with_0.BLANC = BLANC
  _with_0.NOIR = NOIR
  _with_0.REG = REG
  _with_0.IRR = IRR
  _with_0.vide = function()
    local j = etat_vide()
    setmetatable(j, {
      __index = _with_0.methodes
    })
    j:recalculer_hachage()
    return j
  end
  _with_0.nouveau = function(opts)
    if opts == nil then
      opts = { }
    end
    local j = etat_vide()
    setmetatable(j, {
      __index = _with_0.methodes
    })
    j:placer_initiale()
    j.victoires = opts.victoires or { }
    j.nul_apres = opts.nul_apres or 100
    j:recalculer_hachage()
    return j
  end
  _with_0.methodes = {
    placer_initiale = function(self)
      for y = 1, ROWS do
        for x = 1, COLS do
          local _continue_0 = false
          repeat
            local code = DISPOSITION[y][x]
            if not (code and code ~= "") then
              _continue_0 = true
              break
            end
            local p = nil
            if code == "BP" then
              p = creer_pyramide(BLANC, PYRAMIDE_BLANCHE)
            elseif code == "NP" then
              p = creer_pyramide(NOIR, PYRAMIDE_NOIRE)
            else
              p = parse_code(code)
            end
            self.c[idx(x, y)] = p
            _continue_0 = true
          until true
          if not _continue_0 then
            break
          end
        end
      end
    end,
    recalculer_hachage = function(self)
      self.h1, self.h2 = 0, 0
      for i = 1, NCASES do
        local p = self.c[i]
        if p then
          local id = id_piece(p)
          self.h1 = bxor(self.h1, Z[i][id][1])
          self.h2 = bxor(self.h2, Z[i][id][2])
        end
      end
      for j = BLANC, NOIR do
        local _list_0 = self.reserve[j]
        for _index_0 = 1, #_list_0 do
          local p = _list_0[_index_0]
          local id = id_piece(p)
          self.h1 = bxor(self.h1, ZRES[j][id][1])
          self.h2 = bxor(self.h2, ZRES[j][id][2])
        end
      end
      local t = ZT[self.trait]
      self.h1 = bxor(self.h1, t[1])
      self.h2 = bxor(self.h2, t[2])
    end,
    hachage = function(self)
      return self.h1, self.h2
    end,
    piece = function(self, x, y)
      return self.c[idx(x, y)]
    end,
    valeur_en = function(self, x, y)
      local p = self.c[idx(x, y)]
      return p and valeur_piece(p) or 0
    end,
    _set = function(self, i, p, e)
      local old = self.c[i]
      if old then
        local id = id_piece(old)
        self.h1 = bxor(self.h1, Z[i][id][1])
        self.h2 = bxor(self.h2, Z[i][id][2])
      end
      if p then
        local id = id_piece(p)
        self.h1 = bxor(self.h1, Z[i][id][1])
        self.h2 = bxor(self.h2, Z[i][id][2])
      end
      self.c[i] = p
      e.rev[#e.rev + 1] = {
        kind = "piece",
        i = i,
        old = old
      }
    end,
    _reserve_ajouter = function(self, j, p, e)
      insert(self.reserve[j], p)
      local id = id_piece(p)
      self.h1 = bxor(self.h1, ZRES[j][id][1])
      self.h2 = bxor(self.h2, ZRES[j][id][2])
      e.rev[#e.rev + 1] = {
        kind = "res+",
        j = j,
        p = p
      }
    end,
    _reserve_retirer = function(self, j, p, e)
      local lst = self.reserve[j]
      for k = 1, #lst do
        if lst[k] == p then
          remove(lst, k)
          break
        end
      end
      local id = id_piece(p)
      self.h1 = bxor(self.h1, ZRES[j][id][1])
      self.h2 = bxor(self.h2, ZRES[j][id][2])
      e.rev[#e.rev + 1] = {
        kind = "res-",
        j = j,
        p = p
      }
    end,
    _recolorer = function(self, entry, coul)
      if entry.forme == "pyramide" then
        return {
          forme = "pyramide",
          couleur = coul,
          etages = (function()
            local _accum_0 = { }
            local _len_0 = 1
            local _list_0 = entry.etages
            for _index_0 = 1, #_list_0 do
              local x = _list_0[_index_0]
              _accum_0[_len_0] = {
                forme = x.forme,
                couleur = coul,
                valeur = x.valeur
              }
              _len_0 = _len_0 + 1
            end
            return _accum_0
          end)()
        }
      else
        return {
          forme = entry.forme,
          couleur = coul,
          valeur = entry.valeur
        }
      end
    end,
    _capturer = function(self, v, e)
      local i = idx(v.pos[1], v.pos[2])
      local p = self.c[i]
      if not (p) then
        return 
      end
      if v.etage and p.forme == "pyramide" then
        local oldid = id_piece(p)
        self.h1 = bxor(self.h1, Z[i][oldid][1])
        self.h2 = bxor(self.h2, Z[i][oldid][2])
        local stage = p.etages[v.etage]
        remove(p.etages, v.etage)
        self:_reserve_ajouter(self.trait, {
          forme = stage.forme,
          couleur = stage.couleur,
          valeur = stage.valeur
        }, e)
        e.rev[#e.rev + 1] = {
          kind = "etage",
          i = i,
          p = p,
          k = v.etage,
          stage = stage
        }
        if #p.etages == 0 then
          self.c[i] = nil
        else
          local newid = id_piece(p)
          self.h1 = bxor(self.h1, Z[i][newid][1])
          self.h2 = bxor(self.h2, Z[i][newid][2])
        end
      else
        self:_reserve_ajouter(self.trait, p, e)
        return self:_set(i, nil, e)
      end
    end,
    _a_un_mouvement = function(self, i, p)
      local x, y = XI[i], YI[i]
      local _list_0 = unites(p)
      for _index_0 = 1, #_list_0 do
        local u = _list_0[_index_0]
        local _list_1 = REG[u.forme]
        for _index_1 = 1, #_list_1 do
          local o = _list_1[_index_1]
          local nx = x + o[1]
          local ny = y + o[2]
          if dans(nx, ny) and not self.c[idx(nx, ny)] and chemin_libre(self.c, x, y, nx, ny) then
            return true
          end
        end
      end
      local _list_1 = unites(p)
      for _index_0 = 1, #_list_1 do
        local u = _list_1[_index_0]
        local _list_2 = IRR[u.forme]
        for _index_1 = 1, #_list_2 do
          local o = _list_2[_index_1]
          local nx = x + o[1]
          local ny = y + o[2]
          if dans(nx, ny) and not self.c[idx(nx, ny)] then
            return true
          end
        end
      end
      return false
    end,
    _encerclement = function(self, e)
      local adv = 3 - self.trait
      local a_retirer = { }
      for i = 1, NCASES do
        local p = self.c[i]
        if p and p.couleur == adv then
          if not (self:_a_un_mouvement(i, p)) then
            a_retirer[#a_retirer + 1] = i
          end
        end
      end
      for _index_0 = 1, #a_retirer do
        local i = a_retirer[_index_0]
        local p = self.c[i]
        self:_reserve_ajouter(self.trait, p, e)
        self:_set(i, nil, e)
      end
    end,
    jouer = function(self, coup)
      local e = {
        oldtrait = self.trait,
        rev = { },
        oldh1 = self.h1,
        oldh2 = self.h2
      }
      insert(self.pile, e)
      if coup.type == "retour" then
        local entry = coup.choix.entry
        self:_reserve_retirer(self.trait, entry, e)
        local np = self:_recolorer(entry, self.trait)
        self:_set(idx(coup.arrivee[1], coup.arrivee[2]), np, e)
      else
        local x0, y0 = coup.depart[1], coup.depart[2]
        local x1, y1 = coup.arrivee[1], coup.arrivee[2]
        local p = self.c[idx(x0, y0)]
        self:_set(idx(x0, y0), nil, e)
        self:_set(idx(x1, y1), p, e)
        local _list_0 = coup.victimes
        for _index_0 = 1, #_list_0 do
          local v = _list_0[_index_0]
          self:_capturer(v, e)
        end
        self:_encerclement(e)
      end
      local t0 = ZT[self.trait]
      self.h1 = bxor(self.h1, t0[1])
      self.h2 = bxor(self.h2, t0[2])
      self.trait = 3 - self.trait
      local t1 = ZT[self.trait]
      self.h1 = bxor(self.h1, t1[1])
      self.h2 = bxor(self.h2, t1[2])
      self._ccoups = nil
    end,
    annuler = function(self)
      local e = remove(self.pile)
      if not (e) then
        return 
      end
      local rev = e.rev
      for k = #rev, 1, -1 do
        local r = rev[k]
        if r.kind == "piece" then
          self.c[r.i] = r.old
        elseif r.kind == "etage" then
          insert(r.p.etages, r.k, r.stage)
          self.c[r.i] = r.p
        elseif r.kind == "res+" then
          local lst = self.reserve[r.j]
          for m = #lst, 1, -1 do
            if lst[m] == r.p then
              remove(lst, m)
              break
            end
          end
        else
          insert(self.reserve[r.j], r.p)
        end
      end
      self.trait = e.oldtrait
      self.h1 = e.oldh1
      self.h2 = e.oldh2
      self._ccoups = nil
    end,
    _cases_moitie = function(self, j)
      local res = { }
      local y0 = j == BLANC and 1 or 9
      local y1 = j == BLANC and 8 or 16
      for y = y0, y1 do
        for x = 1, COLS do
          res[#res + 1] = {
            x,
            y
          }
        end
      end
      return res
    end,
    generer = function(self, prune)
      local res = { }
      local ennemis_all = { }
      for i = 1, NCASES do
        local p = self.c[i]
        if p and p.couleur == 3 - self.trait then
          ennemis_all[#ennemis_all + 1] = {
            i = i,
            x = XI[i],
            y = YI[i],
            p = p
          }
        end
      end
      for i = 1, NCASES do
        local p = self.c[i]
        if p and p.couleur == self.trait then
          local ox, oy = XI[i], YI[i]
          local allies = { }
          for k = 1, NCASES do
            local q = self.c[k]
            if q and q.couleur == self.trait and k ~= i then
              local _list_0 = unites(q)
              for _index_0 = 1, #_list_0 do
                local u = _list_0[_index_0]
                allies[#allies + 1] = {
                  forme = u.forme,
                  valeur = u.valeur,
                  x = XI[k],
                  y = YI[k]
                }
              end
            end
          end
          local _list_0 = mouvements_piece(self.c, ox, oy, p, ennemis_all, allies)
          for _index_0 = 1, #_list_0 do
            local m = _list_0[_index_0]
            res[#res + 1] = m
          end
        end
      end
      local resv = self.reserve[self.trait]
      if #resv > 0 then
        local vus = { }
        local cases = prune and CASES_RETOUR[self.trait] or self:_cases_moitie(self.trait)
        for _index_0 = 1, #resv do
          local entry = resv[_index_0]
          local k = cle_piece(entry)
          if not (vus[k]) then
            vus[k] = true
            for _index_1 = 1, #cases do
              local pos = cases[_index_1]
              if not self.c[idx(pos[1], pos[2])] then
                res[#res + 1] = {
                  type = "retour",
                  depart = nil,
                  arrivee = {
                    pos[1],
                    pos[2]
                  },
                  victimes = { },
                  choix = {
                    entry = entry
                  }
                }
              end
            end
          end
        end
      end
      return res
    end,
    coups = function(self)
      if self._ccoups and self._ch1 == self.h1 and self._ch2 == self.h2 and self._ctrait == self.trait then
        return self._ccoups
      end
      local r = self:generer(true)
      self._ch1, self._ch2, self._ctrait, self._ccoups = self.h1, self.h2, self.trait, r
      return r
    end,
    coups_complets = function(self)
      return self:generer(false)
    end,
    coups_reguliers_depuis = function(self, x, y)
      local res = { }
      local p = self.c[idx(x, y)]
      if not (p) then
        return res
      end
      local _list_0 = unites(p)
      for _index_0 = 1, #_list_0 do
        local u = _list_0[_index_0]
        local _list_1 = REG[u.forme]
        for _index_1 = 1, #_list_1 do
          local o = _list_1[_index_1]
          local nx = x + o[1]
          local ny = y + o[2]
          if dans(nx, ny) and not self.c[idx(nx, ny)] and chemin_libre(self.c, x, y, nx, ny) then
            res[#res + 1] = {
              nx,
              ny
            }
          end
        end
      end
      return res
    end,
    fin = function(self)
      if #self:coups() == 0 then
        return 0
      end
      return nil
    end,
    vainqueur = function(self)
      if #self:coups() == 0 then
        return "nul"
      end
      return nil
    end,
    raison_fin = function(self)
      if #self:coups() == 0 then
        return "nul"
      end
      return nil
    end,
    evaluer = function(self)
      local s = 0
      for i = 1, NCASES do
        local p = self.c[i]
        if p then
          local v = valeur_piece(p)
          if p.couleur == self.trait then
            s = s + v
          else
            s = s - v
          end
        end
      end
      return s
    end,
    ordre = function(self, coup)
      if coup.type == "retour" then
        return -1
      end
      local s = 0
      local _list_0 = coup.victimes
      for _index_0 = 1, #_list_0 do
        local v = _list_0[_index_0]
        local p = self.c[idx(v.pos[1], v.pos[2])]
        s = s + (1000 + (p and valeur_piece(p) or 0))
      end
      return s
    end,
    placer = function(self, forme, coul, valeur, x, y)
      self.c[idx(x, y)] = {
        forme = forme,
        couleur = coul,
        valeur = valeur
      }
      return self:recalculer_hachage()
    end,
    placer_pyramide = function(self, coul, x, y, etages)
      self.c[idx(x, y)] = {
        forme = "pyramide",
        couleur = coul,
        etages = (function()
          local _accum_0 = { }
          local _len_0 = 1
          for _index_0 = 1, #etages do
            local e = etages[_index_0]
            _accum_0[_len_0] = {
              forme = e.forme,
              couleur = e.couleur or coul,
              valeur = e.valeur
            }
            _len_0 = _len_0 + 1
          end
          return _accum_0
        end)()
      }
      return self:recalculer_hachage()
    end,
    donner_reserve = function(self, coul, forme, valeur)
      insert(self.reserve[coul], {
        forme = forme,
        couleur = coul,
        valeur = valeur
      })
      return self:recalculer_hachage()
    end
  }
  return _with_0
end
