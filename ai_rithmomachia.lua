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
local Notation = require("bg_notation")
local BLANC = 1
local NOIR = 2
local MAT = 1000000
local COLS = 8
local ROWS = 16
local NCASES = COLS * ROWS
local CHEMIN_MODULE = (debug.getinfo(1, "S")).source:match("^@?(.*)/")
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
local lire_disposition
lire_disposition = function()
  local chemin = tostring(CHEMIN_MODULE) .. "/rithmomachia.csv"
  local f = io.open(chemin)
  if not (f) then
    error("rithmomachia.csv introuvable (" .. tostring(chemin) .. ")")
  end
  local texte = f:read("*a")
  f:close()
  local lignes
  do
    local _accum_0 = { }
    local _len_0 = 1
    for l in texte:gmatch("[^\r\n]+") do
      _accum_0[_len_0] = l
      _len_0 = _len_0 + 1
    end
    lignes = _accum_0
  end
  if not (#lignes == ROWS) then
    error("rithmomachia.csv : " .. tostring(#lignes) .. " lignes, " .. tostring(ROWS) .. " attendues")
  end
  local dispo = { }
  local pyramides = { }
  for i, l in ipairs(lignes) do
    local champs
    do
      local _accum_0 = { }
      local _len_0 = 1
      for c in l:gmatch("([^,]*),?") do
        _accum_0[_len_0] = c:match("^%s*(.-)%s*$")
        _len_0 = _len_0 + 1
      end
      champs = _accum_0
    end
    if #champs > COLS then
      champs[#champs] = nil
    end
    if not (#champs == COLS) then
      error("rithmomachia.csv ligne " .. tostring(i) .. " : " .. tostring(#champs) .. " cases, " .. tostring(COLS) .. " attendues")
    end
    dispo[i] = { }
    for x = 1, COLS do
      local code = champs[x]
      local base, stages = code:match("^([BN]P)%((.-)%)$")
      if base then
        local lettre = base:sub(1, 1)
        local coul = lettre == "B" and BLANC or NOIR
        local etages = { }
        for s in stages:gmatch("%S+") do
          if not (s:match("^[RTC]%d+$")) then
            error("rithmomachia.csv ligne " .. tostring(i) .. " : étage invalide '" .. tostring(s) .. "'")
          end
          etages[#etages + 1] = parse_code(tostring(lettre) .. tostring(s))
        end
        if #etages == 0 then
          error("rithmomachia.csv ligne " .. tostring(i) .. " : pyramide " .. tostring(base) .. " sans étage")
        end
        pyramides[coul] = etages
        dispo[i][x] = base
      else
        dispo[i][x] = code
      end
    end
  end
  return dispo, pyramides
end
local DISPOSITION, PYRAMIDES = lire_disposition()
if not (PYRAMIDES[BLANC]) then
  error("rithmomachia.csv : pyramide du camp B absente")
end
if not (PYRAMIDES[NOIR]) then
  error("rithmomachia.csv : pyramide du camp N absente")
end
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
local ZCAP = Zobrist.table(2, 1024)
local ZSANS = Zobrist.table(1, 256)[1]
local ZPJ = Zobrist.table(2, 1)
local VALIDS = { }
local VALIDS_N = 0
local id_valeur
id_valeur = function(v)
  local k = tostring(v)
  local i = VALIDS[k]
  if not (i) then
    VALIDS_N = VALIDS_N + 1
    i = VALIDS_N
    VALIDS[k] = i
    if i > 1024 then
      error("Zobrist captures sature (" .. tostring(i) .. ")")
    end
  end
  return i
end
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
local FORMES3 = {
  "rond",
  "triangle",
  "carre"
}
local VIDE = { }
local COMBOS_VIDE = {
  VIDE
}
local SOURCES = { }
for i = 1, NCASES do
  local x, y = XI[i], YI[i]
  local t = { }
  for _index_0 = 1, #FORMES3 do
    local f = FORMES3[_index_0]
    local lst = { }
    local _list_0 = REG[f]
    for _index_1 = 1, #_list_0 do
      local o = _list_0[_index_1]
      local sx, sy = x - o[1], y - o[2]
      if dans(sx, sy) then
        lst[#lst + 1] = {
          sx,
          sy
        }
      end
    end
    t[f] = lst
  end
  SOURCES[i] = t
end
local CHEMIN = { }
for s = 1, NCASES do
  CHEMIN[s] = { }
end
for s = 1, NCASES do
  local x0, y0 = XI[s], YI[s]
  for d = 1, NCASES do
    local x1, y1 = XI[d], YI[d]
    local dx, dy = x1 - x0, y1 - y0
    if (dx ~= 0 or dy ~= 0) and (dx == 0 or dy == 0 or abs(dx) == abs(dy)) then
      local sx, sy = signe(dx), signe(dy)
      local ch = { }
      local x, y = x0 + sx, y0 + sy
      while x ~= x1 or y ~= y1 do
        ch[#ch + 1] = idx(x, y)
        x = x + sx
        y = y + sy
      end
      CHEMIN[s][d] = ch
    end
  end
end
local REG_T = { }
for s = 1, NCASES do
  local x0, y0 = XI[s], YI[s]
  local t = {
    rond = { },
    triangle = { },
    carre = { }
  }
  for _index_0 = 1, #FORMES3 do
    local f = FORMES3[_index_0]
    local _list_0 = REG[f]
    for _index_1 = 1, #_list_0 do
      local o = _list_0[_index_1]
      local nx, ny = x0 + o[1], y0 + o[2]
      if dans(nx, ny) then
        t[f][idx(nx, ny)] = true
      end
    end
  end
  REG_T[s] = t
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
local FORME_SIMPLE = {
  rond = {
    {
      forme = "rond"
    }
  },
  triangle = {
    {
      forme = "triangle"
    }
  },
  carre = {
    {
      forme = "carre"
    }
  }
}
local formes_de
formes_de = function(p)
  if not (p.forme == "pyramide") then
    return FORME_SIMPLE[p.forme]
  end
  local _accum_0 = { }
  local _len_0 = 1
  local _list_0 = p.etages
  for _index_0 = 1, #_list_0 do
    local e = _list_0[_index_0]
    _accum_0[_len_0] = {
      forme = e.forme
    }
    _len_0 = _len_0 + 1
  end
  return _accum_0
end
local creer_pyramide
creer_pyramide = function(coul, etages)
  return {
    forme = "pyramide",
    couleur = coul,
    etages = (function()
      local _accum_0 = { }
      local _len_0 = 1
      for _index_0 = 1, #etages do
        local e = etages[_index_0]
        _accum_0[_len_0] = {
          forme = e.forme,
          couleur = e.couleur,
          valeur = e.valeur
        }
        _len_0 = _len_0 + 1
      end
      return _accum_0
    end)()
  }
end
local encode_piece
encode_piece = function(p)
  if p.forme == "pyramide" then
    local stages
    do
      local _accum_0 = { }
      local _len_0 = 1
      local _list_0 = p.etages
      for _index_0 = 1, #_list_0 do
        local e = _list_0[_index_0]
        _accum_0[_len_0] = tostring(FORME_LETTRE[e.forme]) .. tostring(e.valeur)
        _len_0 = _len_0 + 1
      end
      stages = _accum_0
    end
    return (tostring(p.couleur) .. "P") .. concat(stages, "+")
  else
    return tostring(p.couleur) .. tostring(FORME_LETTRE[p.forme]) .. tostring(p.valeur)
  end
end
local decode_piece
decode_piece = function(s)
  local coul = tonumber(s:sub(1, 1))
  local lettre = s:sub(2, 2)
  if lettre == "P" then
    local stages = { }
    for part in s:sub(3):gmatch("[^+]+") do
      stages[#stages + 1] = {
        forme = LETTRE_FORME[part:sub(1, 1)],
        couleur = coul,
        valeur = tonumber(part:sub(2))
      }
    end
    return {
      forme = "pyramide",
      couleur = coul,
      etages = stages
    }
  else
    return {
      forme = LETTRE_FORME[lettre],
      couleur = coul,
      valeur = tonumber(s:sub(3))
    }
  end
end
local split_slug
split_slug = function(s)
  local _accum_0 = { }
  local _len_0 = 1
  for t in s:gmatch("[^,]+") do
    _accum_0[_len_0] = t
    _len_0 = _len_0 + 1
  end
  return _accum_0
end
local split_esp
split_esp = function(s)
  local _accum_0 = { }
  local _len_0 = 1
  for t in s:gmatch("[^ ]+") do
    _accum_0[_len_0] = t
    _len_0 = _len_0 + 1
  end
  return _accum_0
end
local case_nom
case_nom = function(x, y)
  return Notation.nom(COLS + 1 - x, y, ROWS, true)
end
local case_moteur
case_moteur = function(nom)
  local x, y = Notation.case(nom, COLS, ROWS, true)
  if not (x) then
    return nil
  end
  return COLS + 1 - x, y
end
local coder_victimes
coder_victimes = function(vs)
  local parts = { }
  for _index_0 = 1, #vs do
    local v = vs[_index_0]
    local s = case_nom(v.pos[1], v.pos[2])
    if v.etage then
      s = s .. ":" .. tostring(v.etage)
    end
    parts[#parts + 1] = s
  end
  return concat(parts, ",")
end
local decoder_victimes
decoder_victimes = function(texte)
  local vs = { }
  for part in (texte or ""):gmatch("[^,]+") do
    local nom = (part:match("^([%a%d]+):%d+$")) or part
    local etage = tonumber(part:match(":(%d+)$"))
    local x, y = case_moteur(nom)
    if not (x) then
      return nil
    end
    vs[#vs + 1] = {
      pos = {
        x,
        y
      },
      etage = etage
    }
  end
  return vs
end
local cle_reserve
cle_reserve = function(p)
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
    return (tostring(p.couleur) .. "P{") .. concat(cs, "+") .. "}"
  else
    return tostring(p.couleur) .. tostring(FORME_LETTRE[p.forme]) .. tostring(p.valeur)
  end
end
local piece_depuis_cle
piece_depuis_cle = function(s)
  local coul, lettre, val = s:match("^(%d)([RTC])(%d+)$")
  if coul then
    return {
      forme = LETTRE_FORME[lettre],
      couleur = tonumber(coul),
      valeur = tonumber(val)
    }
  end
  local stages
  coul, stages = s:match("^(%d)P%{(.*)%}$")
  if not (coul) then
    return nil
  end
  local etages = { }
  for part in stages:gmatch("[^+]+") do
    local f, v = part:match("^([RTC])(%d+)$")
    if not (f) then
      return nil
    end
    etages[#etages + 1] = {
      forme = LETTRE_FORME[f],
      couleur = tonumber(coul),
      valeur = tonumber(v)
    }
  end
  if #etages == 0 then
    return nil
  end
  return {
    forme = "pyramide",
    couleur = tonumber(coul),
    etages = etages
  }
end
local codage_coup
codage_coup = function(c)
  if c.type == "retour" then
    return "+" .. tostring(case_nom(c.arrivee[1], c.arrivee[2])) .. "=" .. tostring(cle_reserve(c.choix.entry))
  end
  local base = case_nom(c.depart[1], c.depart[2])
  local va = c.victimes_avant
  if va and #va > 0 then
    base = base .. ("x" .. coder_victimes(va))
    base = base .. (">" .. case_nom(c.relais[1], c.relais[2]))
  end
  base = base .. case_nom(c.arrivee[1], c.arrivee[2])
  local vs = c.victimes
  if not (vs and #vs > 0) then
    return base
  end
  return base .. "x" .. coder_victimes(vs)
end
local decodage_coup
decodage_coup = function(s)
  if not (type(s) == "string" and s ~= "") then
    return nil
  end
  if s:sub(1, 1) == "+" then
    local nom, cle = s:match("^%+(%a%d+)=(.+)$")
    if not (nom and cle) then
      return nil
    end
    local x, y = case_moteur(nom)
    if not (x) then
      return nil
    end
    local entry = piece_depuis_cle(cle)
    if not (entry) then
      return nil
    end
    return {
      type = "retour",
      depart = nil,
      arrivee = {
        x,
        y
      },
      victimes = { },
      victimes_avant = { },
      relais = nil,
      choix = {
        entry = entry
      }
    }
  end
  local gauche = nil
  local queue = s
  if s:find(">", 1, true) then
    gauche, queue = s:match("^([^>]*)>(.*)$")
    if not (gauche and queue ~= "") then
      return nil
    end
  end
  local va = { }
  local relais = nil
  local partir = gauche or queue
  local dnom = partir:match("^(%a%d+)")
  if not (dnom) then
    return nil
  end
  local dx, dy = case_moteur(dnom)
  if not (dx) then
    return nil
  end
  local restant = partir:sub(#dnom + 1)
  if gauche then
    if not (restant:sub(1, 1) == "x" and #restant > 1) then
      return nil
    end
    va = decoder_victimes(restant:sub(2))
    if not (va and #va > 0) then
      return nil
    end
    local rnom = queue:match("^(%a%d+)")
    if not (rnom) then
      return nil
    end
    local rx, ry = case_moteur(rnom)
    if not (rx) then
      return nil
    end
    relais = {
      rx,
      ry
    }
    queue = queue:sub(#rnom + 1)
  else
    queue = restant
  end
  local anom = queue:match("^(%a%d+)")
  if not (anom) then
    return nil
  end
  local ax, ay = case_moteur(anom)
  if not (ax) then
    return nil
  end
  queue = queue:sub(#anom + 1)
  local vs = { }
  if queue ~= "" then
    if not (queue:sub(1, 1) == "x" and #queue > 1) then
      return nil
    end
    vs = decoder_victimes(queue:sub(2))
    if not (vs and #vs > 0) then
      return nil
    end
  end
  return {
    type = "mouvement",
    depart = {
      dx,
      dy
    },
    arrivee = {
      ax,
      ay
    },
    victimes = vs,
    victimes_avant = va,
    relais = relais,
    choix = { }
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
local capture_possible
capture_possible = function(us, n_u, reg, d, av, av_n, vval)
  for i = 1, n_u do
    local u = us[i]
    local aval = u.valeur
    if reg[i] and aval == vval then
      return true
    end
    if d then
      if aval * d == vval or vval * d == aval then
        return true
      end
      if est_puissance_relation(aval, vval, d) then
        return true
      end
    end
    if reg[i] then
      for k = 1, av_n do
        if valide_paire(aval, av[k], vval) then
          return true
        end
      end
    end
  end
  return false
end
local candidats_allies
candidats_allies = function(c, col, mi, vi, av)
  local n = 0
  local src = SOURCES[vi]
  for _index_0 = 1, #FORMES3 do
    local f = FORMES3[_index_0]
    local _list_0 = src[f]
    for _index_1 = 1, #_list_0 do
      local _continue_0 = false
      repeat
        local s = _list_0[_index_1]
        local si = idx(s[1], s[2])
        if si == mi then
          _continue_0 = true
          break
        end
        local q = c[si]
        if not (q and q.couleur == col) then
          _continue_0 = true
          break
        end
        local ch = CHEMIN[si][vi]
        local libre = true
        for k = 1, #ch do
          if c[ch[k]] then
            libre = false
            break
          end
        end
        if not (libre) then
          _continue_0 = true
          break
        end
        if q.forme == f then
          n = n + 1
          av[n] = q.valeur
        elseif q.forme == "pyramide" then
          local _list_1 = q.etages
          for _index_2 = 1, #_list_1 do
            local e = _list_1[_index_2]
            if e.forme == f then
              n = n + 1
              av[n] = e.valeur
            end
          end
        end
        _continue_0 = true
      until true
      if not _continue_0 then
        break
      end
    end
  end
  return n
end
local sous_ensembles
sous_ensembles = function(choix, k, courant, res)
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
    sous_ensembles(choix, k + 1, courant, res)
    courant[#courant] = nil
  end
  return sous_ensembles(choix, k + 1, courant, res)
end
local produit
produit = function(listes, k, courant, res)
  if k > #listes then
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
  local _list_0 = listes[k]
  for _index_0 = 1, #_list_0 do
    local opt = _list_0[_index_0]
    courant[#courant + 1] = opt
    produit(listes, k + 1, courant, res)
    courant[#courant] = nil
  end
end
local options_capture
options_capture = function(c, mx, my, us, n_u, piece, ennemis, av)
  local choix = { }
  local mi = idx(mx, my)
  local col = piece.couleur
  local reg = { }
  local optbuf = { }
  for _index_0 = 1, #ennemis do
    local en = ennemis[_index_0]
    local vi = en.i
    local ch = CHEMIN[mi][vi]
    local libre = true
    if ch then
      for k = 1, #ch do
        if c[ch[k]] then
          libre = false
          break
        end
      end
    end
    local d = nil
    if libre and ch and #ch >= 1 then
      d = #ch
    end
    local any_reg = false
    for i = 1, n_u do
      local u = us[i]
      if libre and REG_T[mi][u.forme][vi] then
        reg[i] = true
        any_reg = true
      else
        reg[i] = false
      end
    end
    if any_reg or d then
      local av_n = 0
      if any_reg then
        av_n = candidats_allies(c, col, mi, vi, av)
      end
      local vx, vy = en.x, en.y
      local v = en.p
      local opts_n = 0
      if v.forme == "pyramide" then
        if capture_possible(us, n_u, reg, d, av, av_n, valeur_piece(v)) then
          opts_n = opts_n + 1
          optbuf[opts_n] = {
            pos = {
              vx,
              vy
            },
            etage = nil
          }
        end
        for k, e in ipairs(v.etages) do
          if capture_possible(us, n_u, reg, d, av, av_n, e.valeur) then
            opts_n = opts_n + 1
            optbuf[opts_n] = {
              pos = {
                vx,
                vy
              },
              etage = k
            }
          end
        end
      else
        if capture_possible(us, n_u, reg, d, av, av_n, v.valeur) then
          opts_n = opts_n + 1
          optbuf[opts_n] = {
            pos = {
              vx,
              vy
            },
            etage = nil
          }
        end
      end
      if opts_n > 0 then
        local o = { }
        for k = 1, opts_n do
          o[k] = optbuf[k]
        end
        choix[#choix + 1] = o
      end
    end
  end
  return choix
end
local resolutions_capture
resolutions_capture = function(c, mx, my, us, n_u, piece, ennemis, av, complets)
  local choix = options_capture(c, mx, my, us, n_u, piece, ennemis, av)
  if #choix == 0 then
    return COMBOS_VIDE
  end
  local combos = { }
  if complets then
    sous_ensembles(choix, 1, { }, combos)
  else
    produit(choix, 1, { }, combos)
    combos[#combos + 1] = VIDE
  end
  return combos
end
local DESTBUF = { }
for i = 1, 64 do
  DESTBUF[i] = {
    0,
    0,
    false
  }
end
local DESTVUS = { }
local DEST_STAMP = 0
local destinations_piece
destinations_piece = function(c, x, y, us)
  DEST_STAMP = DEST_STAMP + 1
  local stamp = DEST_STAMP
  local n = 0
  local i0 = idx(x, y)
  for _index_0 = 1, #us do
    local u = us[_index_0]
    local _list_0 = REG[u.forme]
    for _index_1 = 1, #_list_0 do
      local o = _list_0[_index_1]
      local nx = x + o[1]
      local ny = y + o[2]
      if dans(nx, ny) then
        local di = idx(nx, ny)
        if not c[di] and DESTVUS[di] ~= stamp then
          local ch = CHEMIN[i0][di]
          local libre = true
          for k = 1, #ch do
            if c[ch[k]] then
              libre = false
              break
            end
          end
          if libre then
            DESTVUS[di] = stamp
            n = n + 1
            local b = DESTBUF[n]
            b[1], b[2], b[3] = nx, ny, true
          end
        end
      end
    end
  end
  for _index_0 = 1, #us do
    local u = us[_index_0]
    local _list_0 = IRR[u.forme]
    for _index_1 = 1, #_list_0 do
      local o = _list_0[_index_1]
      local nx = x + o[1]
      local ny = y + o[2]
      if dans(nx, ny) then
        local di = idx(nx, ny)
        if not c[di] and DESTVUS[di] ~= stamp then
          DESTVUS[di] = stamp
          n = n + 1
          local b = DESTBUF[n]
          b[1], b[2], b[3] = nx, ny, false
        end
      end
    end
  end
  return n
end
local mouvements_piece
mouvements_piece = function(c, x, y, piece, us, n_u, ennemis, av, res, complets)
  local i0 = idx(x, y)
  local n_d = destinations_piece(c, x, y, us)
  for k = 1, n_d do
    local d = DESTBUF[k]
    local nx, ny = d[1], d[2]
    if d[3] then
      local i1 = idx(nx, ny)
      c[i0] = nil
      c[i1] = piece
      local combos = resolutions_capture(c, nx, ny, us, n_u, piece, ennemis, av, complets)
      c[i1] = nil
      c[i0] = piece
      for _index_0 = 1, #combos do
        local combo = combos[_index_0]
        res[#res + 1] = {
          type = "mouvement",
          depart = {
            x,
            y
          },
          arrivee = {
            nx,
            ny
          },
          victimes = combo,
          victimes_avant = VIDE,
          relais = nil,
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
          nx,
          ny
        },
        victimes = VIDE,
        victimes_avant = VIDE,
        relais = nil,
        choix = { }
      }
    end
  end
  return res
end
local xy_de
xy_de = function(a, b)
  if type(a) == "table" then
    return a[1], a[2]
  end
  return a, b
end
local copie_plateau
copie_plateau = function(c)
  local cc = { }
  for i = 1, NCASES do
    cc[i] = c[i]
  end
  return cc
end
local retirer_victime
retirer_victime = function(cc, v)
  if not (type(v) == "table" and type(v.pos) == "table") then
    return false
  end
  local x, y = v.pos[1], v.pos[2]
  if not (dans(x, y)) then
    return false
  end
  local i = idx(x, y)
  local p = cc[i]
  if not (p) then
    return false
  end
  if not (v.etage) then
    cc[i] = nil
    return true
  end
  if not (p.forme == "pyramide") then
    return false
  end
  local et = { }
  for k, e in ipairs(p.etages) do
    if not (k == v.etage) then
      et[k] = e
    end
  end
  if #et == #p.etages then
    return false
  end
  if #et == 0 then
    cc[i] = nil
  else
    cc[i] = {
      forme = "pyramide",
      couleur = p.couleur,
      etages = et
    }
  end
  return true
end
local mouvement_regulier
mouvement_regulier = function(c, piece, x0, y0, x1, y1)
  local i0, i1 = idx(x0, y0), idx(x1, y1)
  if i0 == i1 then
    return false
  end
  local ok = false
  local _list_0 = formes_de(piece)
  for _index_0 = 1, #_list_0 do
    local u = _list_0[_index_0]
    if REG_T[i0][u.forme][i1] then
      ok = true
      break
    end
  end
  if not (ok) then
    return false
  end
  local ch = CHEMIN[i0][i1]
  if not (ch) then
    return false
  end
  for k = 1, #ch do
    if c[ch[k]] then
      return false
    end
  end
  return true
end
local liste_ennemis
liste_ennemis = function(c, coul)
  local res = { }
  for i = 1, NCASES do
    local p = c[i]
    if p and p.couleur ~= coul then
      res[#res + 1] = {
        i = i,
        x = XI[i],
        y = YI[i],
        p = p
      }
    end
  end
  return res
end
local aplatir
aplatir = function(choix)
  local res = { }
  for _index_0 = 1, #choix do
    local groupe = choix[_index_0]
    for _index_1 = 1, #groupe do
      local opt = groupe[_index_1]
      res[#res + 1] = opt
    end
  end
  return res
end
local option_legale
option_legale = function(opts, v)
  if not (type(v) == "table" and type(v.pos) == "table") then
    return false
  end
  local ev = v.etage or nil
  for _index_0 = 1, #opts do
    local o = opts[_index_0]
    if o.pos[1] == v.pos[1] and o.pos[2] == v.pos[2] and (o.etage or nil) == ev then
      return true
    end
  end
  return false
end
local sans_doublon_case
sans_doublon_case = function(vs)
  local vus = { }
  for _index_0 = 1, #vs do
    local v = vs[_index_0]
    if not (type(v) == "table" and type(v.pos) == "table") then
      return false
    end
    local k = tostring(v.pos[1]) .. "," .. tostring(v.pos[2])
    if vus[k] then
      return false
    end
    vus[k] = true
  end
  return true
end
local destinations_regulieres
destinations_regulieres = function(cc, mx, my, piece)
  local res = { }
  local vus = { }
  local i0 = idx(mx, my)
  local _list_0 = unites(piece)
  for _index_0 = 1, #_list_0 do
    local u = _list_0[_index_0]
    local _list_1 = REG[u.forme]
    for _index_1 = 1, #_list_1 do
      local _continue_0 = false
      repeat
        local o = _list_1[_index_1]
        local nx, ny = mx + o[1], my + o[2]
        if not (dans(nx, ny)) then
          _continue_0 = true
          break
        end
        local ni = idx(nx, ny)
        if vus[ni] or cc[ni] then
          _continue_0 = true
          break
        end
        local ch = CHEMIN[i0][ni]
        local libre = true
        for k = 1, #ch do
          if cc[ch[k]] then
            libre = false
            break
          end
        end
        if not (libre) then
          _continue_0 = true
          break
        end
        vus[ni] = true
        res[#res + 1] = {
          x = nx,
          y = ny,
          regulier = true
        }
        _continue_0 = true
      until true
      if not _continue_0 then
        break
      end
    end
  end
  return res
end
local mouvements_avant
mouvements_avant = function(c, x, y, piece, us, n_u, ennemis, av, res, complets)
  local choix = options_capture(c, x, y, us, n_u, piece, ennemis, av)
  if #choix == 0 then
    return res
  end
  local combos = { }
  if complets then
    sous_ensembles(choix, 1, { }, combos)
  else
    produit(choix, 1, { }, combos)
  end
  for _index_0 = 1, #combos do
    local _continue_0 = false
    repeat
      local combo = combos[_index_0]
      if #combo == 0 then
        _continue_0 = true
        break
      end
      for _index_1 = 1, #combo do
        local _continue_1 = false
        repeat
          local v = combo[_index_1]
          local rx, ry = v.pos[1], v.pos[2]
          local cc = copie_plateau(c)
          local ok = true
          for _index_2 = 1, #combo do
            local w = combo[_index_2]
            if not (retirer_victime(cc, w)) then
              ok = false
              break
            end
          end
          if not (ok) then
            _continue_1 = true
            break
          end
          cc[idx(x, y)] = nil
          cc[idx(rx, ry)] = piece
          local ennemis_apres = liste_ennemis(cc, piece.couleur)
          local _list_0 = destinations_regulieres(cc, rx, ry, piece)
          for _index_2 = 1, #_list_0 do
            local _continue_2 = false
            repeat
              local d = _list_0[_index_2]
              local nx, ny = d.x, d.y
              if nx == x and ny == y then
                _continue_2 = true
                break
              end
              local ni = idx(nx, ny)
              cc[ni] = piece
              local apres = resolutions_capture(cc, nx, ny, us, n_u, piece, ennemis_apres, av, complets)
              cc[ni] = nil
              for _index_3 = 1, #apres do
                local combo_apres = apres[_index_3]
                res[#res + 1] = {
                  type = "mouvement",
                  depart = {
                    x,
                    y
                  },
                  arrivee = {
                    nx,
                    ny
                  },
                  victimes = combo_apres,
                  victimes_avant = combo,
                  relais = {
                    rx,
                    ry
                  },
                  choix = { }
                }
              end
              _continue_2 = true
            until true
            if not _continue_2 then
              break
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
    nul_apres = 100,
    capturees = {
      [BLANC] = { },
      [NOIR] = { }
    },
    pyramide_capturee = {
      [BLANC] = false,
      [NOIR] = false
    },
    sans_progres = 0,
    _gagnant = nil,
    _raison_fin = nil,
    encercles = { },
    sans_verification = false
  }
end
local ORDRE_VICTOIRES = {
  "bonis",
  "corpore",
  "lite",
  "honore",
  "honore_lite",
  "proces",
  "pyramide",
  "magna",
  "superieure",
  "excellentissima"
}
local encode_victoires
encode_victoires = function(v)
  if not (v) then
    return ""
  end
  local parts = { }
  for _index_0 = 1, #ORDRE_VICTOIRES do
    local _continue_0 = false
    repeat
      local cle = ORDRE_VICTOIRES[_index_0]
      local conf = v[cle]
      if not (conf) then
        _continue_0 = true
        break
      end
      if type(conf) == "table" then
        local ks
        do
          local _accum_0 = { }
          local _len_0 = 1
          for k in pairs(conf) do
            _accum_0[_len_0] = k
            _len_0 = _len_0 + 1
          end
          ks = _accum_0
        end
        sort(ks)
        local params
        do
          local _accum_0 = { }
          local _len_0 = 1
          for _index_1 = 1, #ks do
            local k = ks[_index_1]
            _accum_0[_len_0] = tostring(k) .. "=" .. tostring(conf[k])
            _len_0 = _len_0 + 1
          end
          params = _accum_0
        end
        parts[#parts + 1] = (tostring(cle) .. "(") .. concat(params, ",") .. ")"
      else
        parts[#parts + 1] = cle
      end
      _continue_0 = true
    until true
    if not _continue_0 then
      break
    end
  end
  return concat(parts, ";")
end
local decode_victoires
decode_victoires = function(s)
  local v = { }
  if not s or s == "" then
    return v
  end
  for ent in s:gmatch("[^;]+") do
    local _continue_0 = false
    repeat
      local cle, params = ent:match("([%a_]+)%((.*)%)")
      if not (cle) then
        v[ent] = { }
        _continue_0 = true
        break
      end
      local conf = { }
      if params and params ~= "" then
        for kv in params:gmatch("[^,]+") do
          local k, val = kv:match("([%a_]+)=(.+)")
          if val == "true" then
            conf[k] = true
          elseif val == "false" then
            conf[k] = false
          else
            conf[k] = tonumber(val)
          end
        end
      end
      v[cle] = conf
      _continue_0 = true
    until true
    if not _continue_0 then
      break
    end
  end
  return v
end
local TYPES3 = {
  "arithmetique",
  "geometrique",
  "harmonique"
}
local PERMS3 = {
  {
    1,
    2,
    3
  },
  {
    1,
    3,
    2
  },
  {
    2,
    1,
    3
  },
  {
    2,
    3,
    1
  },
  {
    3,
    1,
    2
  },
  {
    3,
    2,
    1
  }
}
local types_progression
types_progression = function(a, b, c)
  local t = { }
  if 2 * b == a + c or 2 * a == b + c or 2 * c == a + b then
    t[#t + 1] = "arithmetique"
  end
  if b * b == a * c or a * a == b * c or c * c == a * b then
    t[#t + 1] = "geometrique"
  end
  if 2 * a * c == b * (a + c) or 2 * a * b == c * (a + b) or 2 * b * c == a * (b + c) then
    t[#t + 1] = "harmonique"
  end
  return t
end
local contient_type
contient_type = function(t, x)
  for _index_0 = 1, #t do
    local y = t[_index_0]
    if y == x then
      return true
    end
  end
  return false
end
local aligne
aligne = function(p1, p2, p3)
  return (p2[1] - p1[1]) * (p3[2] - p1[2]) == (p2[2] - p1[2]) * (p3[1] - p1[1])
end
local _triangle_axial
_triangle_axial = function(a, b, c)
  return (b[1] == a[1] and c[2] == a[2]) or (b[2] == a[2] and c[1] == a[1])
end
local triangle_rectangle_axial
triangle_rectangle_axial = function(p1, p2, p3)
  if _triangle_axial(p1, p2, p3) then
    return true
  end
  if _triangle_axial(p2, p1, p3) then
    return true
  end
  if _triangle_axial(p3, p1, p2) then
    return true
  end
  return false
end
local geometrie3
geometrie3 = function(p1, p2, p3)
  return aligne(p1, p2, p3) or triangle_rectangle_axial(p1, p2, p3)
end
local _para
_para = function(a, b, c, d)
  return a[1] + b[1] == c[1] + d[1] and a[2] + b[2] == c[2] + d[2]
end
local geometrie4
geometrie4 = function(q)
  if aligne(q[1], q[2], q[3]) and aligne(q[1], q[2], q[4]) then
    return true
  end
  if _para(q[1], q[2], q[3], q[4]) then
    return true
  end
  if _para(q[1], q[3], q[2], q[4]) then
    return true
  end
  if _para(q[1], q[4], q[2], q[3]) then
    return true
  end
  return false
end
do
  local _with_0 = { }
  _with_0.MAT = MAT
  _with_0.BLANC = BLANC
  _with_0.NOIR = NOIR
  _with_0.REG = REG
  _with_0.IRR = IRR
  _with_0.PYRAMIDES = PYRAMIDES
  _with_0.codage_coup = codage_coup
  _with_0.decodage_coup = decodage_coup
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
    local v = opts.victoires
    if v == nil or next(v) == nil then
      v = {
        bonis = {
          seuil = 100
        }
      }
    end
    j.victoires = v
    j.nul_apres = opts.nul_apres or 100
    j:recalculer_hachage()
    return j
  end
  _with_0.importer = function(chaine)
    local j = etat_vide()
    setmetatable(j, {
      __index = _with_0.methodes
    })
    for ligne in chaine:gmatch("[^\n]+") do
      local _continue_0 = false
      repeat
        local cle, val = ligne:match("([^=]+)=(.*)")
        if not (cle) then
          _continue_0 = true
          break
        end
        local by = cle:match("^b(%d+)$")
        if by then
          local y = tonumber(by)
          local xs = split_esp(val)
          for x = 1, COLS do
            local t = xs[x]
            if t and t ~= "." then
              j.c[idx(x, y)] = decode_piece(t)
            end
          end
        elseif cle == "trait" then
          j.trait = tonumber(val)
        elseif cle == "nul" then
          j.nul_apres = tonumber(val)
        elseif cle == "sans" then
          j.sans_progres = tonumber(val)
        elseif cle == "gagnant" then
          j._gagnant = val ~= "" and tonumber(val) or nil
          if val == "nul" then
            j._gagnant = val
          end
        elseif cle == "raison" then
          j._raison_fin = val ~= "" and val or nil
        elseif cle == "victoires" then
          j.victoires = decode_victoires(val)
        elseif cle == "reserve1" then
          do
            local _accum_0 = { }
            local _len_0 = 1
            local _list_0 = split_slug(val)
            for _index_0 = 1, #_list_0 do
              local c = _list_0[_index_0]
              _accum_0[_len_0] = decode_piece(c)
              _len_0 = _len_0 + 1
            end
            j.reserve[BLANC] = _accum_0
          end
        elseif cle == "reserve2" then
          do
            local _accum_0 = { }
            local _len_0 = 1
            local _list_0 = split_slug(val)
            for _index_0 = 1, #_list_0 do
              local c = _list_0[_index_0]
              _accum_0[_len_0] = decode_piece(c)
              _len_0 = _len_0 + 1
            end
            j.reserve[NOIR] = _accum_0
          end
        elseif cle == "capturees1" then
          do
            local _accum_0 = { }
            local _len_0 = 1
            local _list_0 = split_slug(val)
            for _index_0 = 1, #_list_0 do
              local c = _list_0[_index_0]
              _accum_0[_len_0] = tonumber(c)
              _len_0 = _len_0 + 1
            end
            j.capturees[BLANC] = _accum_0
          end
        elseif cle == "capturees2" then
          do
            local _accum_0 = { }
            local _len_0 = 1
            local _list_0 = split_slug(val)
            for _index_0 = 1, #_list_0 do
              local c = _list_0[_index_0]
              _accum_0[_len_0] = tonumber(c)
              _len_0 = _len_0 + 1
            end
            j.capturees[NOIR] = _accum_0
          end
        elseif cle == "pyramide1" then
          j.pyramide_capturee[BLANC] = val == "1"
        elseif cle == "pyramide2" then
          j.pyramide_capturee[NOIR] = val == "1"
        elseif cle == "sansverif" then
          j.sans_verification = val == "1"
        end
        _continue_0 = true
      until true
      if not _continue_0 then
        break
      end
    end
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
              p = creer_pyramide(BLANC, PYRAMIDES[BLANC])
            elseif code == "NP" then
              p = creer_pyramide(NOIR, PYRAMIDES[NOIR])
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
      self._ccoups = nil
    end,
    hachage = function(self)
      local x1, x2 = 0, 0
      for j = BLANC, NOIR do
        local _list_0 = self.capturees[j]
        for _index_0 = 1, #_list_0 do
          local v = _list_0[_index_0]
          local id = id_valeur(v)
          x1 = bxor(x1, ZCAP[j][id][1])
          x2 = bxor(x2, ZCAP[j][id][2])
        end
        if self.pyramide_capturee[j] then
          local k = ZPJ[j][1]
          x1 = bxor(x1, k[1])
          x2 = bxor(x2, k[2])
        end
      end
      local s = self.sans_progres
      if s > 255 then
        s = 255
      end
      local k = ZSANS[s + 1]
      return bxor(self.h1, x1, k[1]), bxor(self.h2, x2, k[2])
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
    _enregistrer_capture = function(self, e, valeur)
      insert(self.capturees[self.trait], valeur)
      e.caps[#e.caps + 1] = {
        j = self.trait,
        v = valeur
      }
    end,
    _enregistrer_pyramide = function(self, e)
      local j = self.trait
      if not (self.pyramide_capturee[j]) then
        self.pyramide_capturee[j] = true
        e.pyramide = {
          j = j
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
        self:_enregistrer_capture(e, stage.valeur)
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
          return self:_enregistrer_pyramide(e)
        else
          local newid = id_piece(p)
          self.h1 = bxor(self.h1, Z[i][newid][1])
          self.h2 = bxor(self.h2, Z[i][newid][2])
        end
      else
        self:_enregistrer_capture(e, valeur_piece(p))
        if p.forme == "pyramide" then
          self:_enregistrer_pyramide(e)
        end
        self:_reserve_ajouter(self.trait, p, e)
        return self:_set(i, nil, e)
      end
    end,
    _encerclee = function(self, i, p, coul)
      local x, y = XI[i], YI[i]
      local _list_0 = formes_de(p)
      for _index_0 = 1, #_list_0 do
        local u = _list_0[_index_0]
        local _list_1 = REG[u.forme]
        for _index_1 = 1, #_list_1 do
          local _continue_0 = false
          repeat
            local o = _list_1[_index_1]
            local nx, ny = x + o[1], y + o[2]
            if not (dans(nx, ny)) then
              _continue_0 = true
              break
            end
            local di = idx(nx, ny)
            local q = self.c[di]
            if q then
              if not (q.couleur == coul) then
                return false
              end
            else
              local ch = CHEMIN[i][di]
              local bloque = false
              for k = 1, #ch do
                local b = self.c[ch[k]]
                if b then
                  bloque = true
                  if not (b.couleur == coul) then
                    return false
                  end
                end
              end
              if not (bloque) then
                return false
              end
            end
            _continue_0 = true
          until true
          if not _continue_0 then
            break
          end
        end
        local _list_2 = IRR[u.forme]
        for _index_1 = 1, #_list_2 do
          local _continue_0 = false
          repeat
            local o = _list_2[_index_1]
            local nx, ny = x + o[1], y + o[2]
            if not (dans(nx, ny)) then
              _continue_0 = true
              break
            end
            local q = self.c[idx(nx, ny)]
            if not (q) then
              return false
            end
            if not (q.couleur == coul) then
              return false
            end
            _continue_0 = true
          until true
          if not _continue_0 then
            break
          end
        end
      end
      return true
    end,
    _encerclement = function(self, e)
      local coul = self.trait
      local adv = 3 - coul
      local victimes = { }
      for i = 1, NCASES do
        local p = self.c[i]
        if p and p.couleur == adv and self:_encerclee(i, p, coul) then
          victimes[#victimes + 1] = {
            pos = {
              XI[i],
              YI[i]
            },
            etage = nil
          }
        end
      end
      for _index_0 = 1, #victimes do
        local v = victimes[_index_0]
        self:_capturer(v, e)
      end
      self.encercles = victimes
      return #victimes
    end,
    jouer = function(self, coup)
      local e = {
        oldtrait = self.trait,
        rev = { },
        oldh1 = self.h1,
        oldh2 = self.h2,
        caps = { },
        old_sans = self.sans_progres,
        old_gagnant = self._gagnant,
        old_raison = self._raison_fin,
        pyramide = nil
      }
      insert(self.pile, e)
      local a_capture = false
      local va = coup.victimes_avant or { }
      if coup.type == "retour" then
        local entry = coup.choix.entry
        self:_reserve_retirer(self.trait, entry, e)
        local np = self:_recolorer(entry, self.trait)
        self:_set(idx(coup.arrivee[1], coup.arrivee[2]), np, e)
      else
        local x0, y0 = coup.depart[1], coup.depart[2]
        local x1, y1 = coup.arrivee[1], coup.arrivee[2]
        local p = self.c[idx(x0, y0)]
        for _index_0 = 1, #va do
          local v = va[_index_0]
          self:_capturer(v, e)
        end
        if coup.relais then
          local rx, ry = coup.relais[1], coup.relais[2]
          self:_set(idx(x0, y0), nil, e)
          self:_set(idx(rx, ry), p, e)
          x0, y0 = rx, ry
        end
        self:_set(idx(x0, y0), nil, e)
        self:_set(idx(x1, y1), p, e)
        local _list_0 = coup.victimes
        for _index_0 = 1, #_list_0 do
          local v = _list_0[_index_0]
          self:_capturer(v, e)
        end
        a_capture = #va > 0 or #coup.victimes > 0
        local n_enc = self:_encerclement(e)
        if n_enc > 0 then
          a_capture = true
        end
      end
      if coup.type == "retour" or a_capture then
        self.sans_progres = 0
      else
        self.sans_progres = self.sans_progres + 1
      end
      if not (self._gagnant) then
        local cle = self:_victoire_apres_tour(self.trait)
        if cle then
          self._gagnant = self.trait
          self._raison_fin = cle
        end
      end
      if not self._gagnant and self.sans_progres >= self.nul_apres then
        self._gagnant = "nul"
        self._raison_fin = "nul"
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
      for k = #e.caps, 1, -1 do
        remove(self.capturees[e.caps[k].j])
      end
      if e.pyramide then
        self.pyramide_capturee[e.pyramide.j] = false
      end
      self.sans_progres = e.old_sans
      self._gagnant = e.old_gagnant
      self._raison_fin = e.old_raison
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
      local propres = { }
      for i = 1, NCASES do
        local p = self.c[i]
        if p then
          if p.couleur == 3 - self.trait then
            ennemis_all[#ennemis_all + 1] = {
              i = i,
              x = XI[i],
              y = YI[i],
              p = p
            }
          else
            propres[#propres + 1] = i
          end
        end
      end
      local av = { }
      for k = 1, #propres do
        local i = propres[k]
        local p = self.c[i]
        local us = unites(p)
        mouvements_piece(self.c, XI[i], YI[i], p, us, #us, ennemis_all, av, res, not prune)
        if not (self.sans_verification) then
          mouvements_avant(self.c, XI[i], YI[i], p, us, #us, ennemis_all, av, res, not prune)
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
                  victimes_avant = VIDE,
                  relais = nil,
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
    _options_libres = function(self)
      local res = { }
      local adv = 3 - self.trait
      for i = 1, NCASES do
        local _continue_0 = false
        repeat
          local p = self.c[i]
          if not (p and p.couleur == adv) then
            _continue_0 = true
            break
          end
          res[#res + 1] = {
            pos = {
              XI[i],
              YI[i]
            },
            etage = nil
          }
          if p.forme == "pyramide" then
            for k, e in ipairs(p.etages) do
              res[#res + 1] = {
                pos = {
                  XI[i],
                  YI[i]
                },
                etage = k
              }
            end
          end
          _continue_0 = true
        until true
        if not _continue_0 then
          break
        end
      end
      return res
    end,
    _victime_ennemie = function(self, p, v)
      if not (type(v) == "table" and type(v.pos) == "table") then
        return false
      end
      local x, y = v.pos[1], v.pos[2]
      if not (x and dans(x, y)) then
        return false
      end
      local q = self.c[idx(x, y)]
      if not (q and q.couleur ~= p.couleur) then
        return false
      end
      if v.etage then
        if not (q.forme == "pyramide" and q.etages[v.etage]) then
          return false
        end
      end
      return true
    end,
    _simuler_avant = function(self, depart, relais, victimes_avant)
      local dx, dy = xy_de(depart)
      local rx, ry = xy_de(relais)
      if not (dx and rx and dans(dx, dy) and dans(rx, ry)) then
        return nil
      end
      local p = self.c[idx(dx, dy)]
      if not (p) then
        return nil
      end
      local cc = copie_plateau(self.c)
      local _list_0 = (victimes_avant or { })
      for _index_0 = 1, #_list_0 do
        local v = _list_0[_index_0]
        if not (retirer_victime(cc, v)) then
          return nil
        end
      end
      cc[idx(dx, dy)] = nil
      cc[idx(rx, ry)] = p
      return {
        cc = cc,
        mx = rx,
        my = ry,
        piece = p
      }
    end,
    _simuler_coup = function(self, depart, arrivee, victimes_avant, relais)
      local dx, dy = xy_de(depart)
      local ax, ay = xy_de(arrivee)
      if not (dx and ax and dans(dx, dy) and dans(ax, ay)) then
        return nil
      end
      local p = self.c[idx(dx, dy)]
      if not (p) then
        return nil
      end
      local va = victimes_avant or { }
      local sim = self:_simuler_avant(depart, (relais or depart), va)
      if not (sim) then
        return nil
      end
      local cc, mx, my = sim.cc, sim.mx, sim.my
      if relais and not mouvement_regulier(cc, p, mx, my, ax, ay) then
        return nil
      end
      cc[idx(mx, my)] = nil
      if cc[idx(ax, ay)] then
        return nil
      end
      local regulier = mouvement_regulier(cc, p, mx, my, ax, ay)
      cc[idx(ax, ay)] = p
      return {
        cc = cc,
        piece = p,
        regulier = regulier
      }
    end,
    _destinations_regulieres = function(self, cc, mx, my, piece)
      return destinations_regulieres(cc, mx, my, piece)
    end,
    captures_avant = function(self, case)
      local x, y = xy_de(case)
      if not (x and dans(x, y)) then
        return { }
      end
      local p = self.c[idx(x, y)]
      if not (p) then
        return { }
      end
      if self.sans_verification then
        return self:_options_libres()
      end
      local us = unites(p)
      return aplatir(options_capture(self.c, x, y, us, #us, p, liste_ennemis(self.c, p.couleur), { }))
    end,
    destinations = function(self, case, relais, victimes_avant)
      local x, y = xy_de(case)
      if not (x and dans(x, y)) then
        return { }
      end
      local p = self.c[idx(x, y)]
      if not (p) then
        return { }
      end
      if self.sans_verification then
        local res = { }
        for yy = 1, ROWS do
          for xx = 1, COLS do
            if not (self.c[idx(xx, yy)]) then
              res[#res + 1] = {
                x = xx,
                y = yy,
                regulier = true
              }
            end
          end
        end
        return res
      end
      local res = { }
      if relais then
        local rx, ry = xy_de(relais)
        if not (rx and dans(rx, ry)) then
          return res
        end
        if victimes_avant then
          local sim = self:_simuler_avant(case, relais, victimes_avant)
          if not (sim) then
            return res
          end
          return self:_destinations_regulieres(sim.cc, sim.mx, sim.my, sim.piece)
        end
        local cc = copie_plateau(self.c)
        cc[idx(x, y)] = nil
        cc[idx(rx, ry)] = p
        return self:_destinations_regulieres(cc, rx, ry, p)
      end
      local n = destinations_piece(self.c, x, y, unites(p))
      for k = 1, n do
        local b = DESTBUF[k]
        res[#res + 1] = {
          x = b[1],
          y = b[2],
          regulier = b[3]
        }
      end
      return res
    end,
    captures_apres = function(self, depart, arrivee, victimes_avant, relais)
      local dx, dy = xy_de(depart)
      if not (dx and dans(dx, dy) and self.c[idx(dx, dy)]) then
        return { }
      end
      local sim = self:_simuler_coup(depart, arrivee, victimes_avant, relais)
      if not (sim) then
        return { }
      end
      if not (sim.regulier) then
        return { }
      end
      if self.sans_verification then
        return self:_options_libres()
      end
      local ax, ay = xy_de(arrivee)
      local p = sim.piece
      local us = unites(p)
      return aplatir(options_capture(sim.cc, ax, ay, us, #us, p, liste_ennemis(sim.cc, p.couleur), { }))
    end,
    coup_legal = function(self, coup)
      if not (type(coup) == "table") then
        return false
      end
      if coup.type == "retour" then
        local ax, ay = xy_de(coup.arrivee)
        if not (ax and dans(ax, ay)) then
          return false
        end
        if not ((self.trait == BLANC and ay <= 8) or (self.trait == NOIR and ay >= 9)) then
          return false
        end
        if self.c[idx(ax, ay)] then
          return false
        end
        local entry = coup.choix and coup.choix.entry
        if not (entry) then
          return false
        end
        local cle = cle_reserve(entry)
        local _list_0 = self.reserve[self.trait]
        for _index_0 = 1, #_list_0 do
          local p = _list_0[_index_0]
          if cle_reserve(p) == cle then
            coup.choix.entry = p
            return true
          end
        end
        return false
      end
      if not (coup.type == "mouvement") then
        return false
      end
      local dx, dy = xy_de(coup.depart)
      local ax, ay = xy_de(coup.arrivee)
      if not (dx and ax and dans(dx, dy) and dans(ax, ay)) then
        return false
      end
      if dx == ax and dy == ay then
        return false
      end
      local p = self.c[idx(dx, dy)]
      if not (p and p.couleur == self.trait) then
        return false
      end
      local va = coup.victimes_avant or { }
      local vs = coup.victimes or { }
      if not (sans_doublon_case(va) and sans_doublon_case(vs)) then
        return false
      end
      for _index_0 = 1, #va do
        local v = va[_index_0]
        if not (self:_victime_ennemie(p, v)) then
          return false
        end
      end
      for _index_0 = 1, #vs do
        local v = vs[_index_0]
        if not (self:_victime_ennemie(p, v)) then
          return false
        end
      end
      if coup.relais then
        local rx, ry = xy_de(coup.relais)
        if not (rx and dans(rx, ry)) then
          return false
        end
        local sur_victime = false
        for _index_0 = 1, #va do
          local v = va[_index_0]
          if v.pos[1] == rx and v.pos[2] == ry then
            sur_victime = true
          end
        end
        if not (sur_victime) then
          return false
        end
      elseif #va > 0 then
        return false
      end
      local sim = self:_simuler_coup(coup.depart, coup.arrivee, va, coup.relais)
      if not (sim) then
        return false
      end
      if self.sans_verification then
        return true
      end
      if not (coup.relais) then
        local atteignable = false
        local n = destinations_piece(self.c, dx, dy, unites(p))
        for k = 1, n do
          local b = DESTBUF[k]
          if b[1] == ax and b[2] == ay then
            atteignable = true
            break
          end
        end
        if not (atteignable) then
          return false
        end
      end
      local opts_avant = self:captures_avant(coup.depart)
      for _index_0 = 1, #va do
        local v = va[_index_0]
        if not (option_legale(opts_avant, v)) then
          return false
        end
      end
      if not (sim.regulier) then
        return #vs == 0
      end
      local opts_apres = self:captures_apres(coup.depart, coup.arrivee, va, coup.relais)
      for _index_0 = 1, #vs do
        local v = vs[_index_0]
        if not (option_legale(opts_apres, v)) then
          return false
        end
      end
      return true
    end,
    _somme_capturees = function(self, j)
      local s = 0
      local _list_0 = self.capturees[j]
      for _index_0 = 1, #_list_0 do
        local v = _list_0[_index_0]
        s = s + v
      end
      return s
    end,
    _lite = function(self, j, seuil, chiffres)
      local cap = chiffres
      local dp = { }
      for c = 0, cap do
        dp[c] = -1
      end
      dp[0] = 0
      local _list_0 = self.capturees[j]
      for _index_0 = 1, #_list_0 do
        local v = _list_0[_index_0]
        local d = #tostring(v)
        if d <= cap then
          for c = cap, d, -1 do
            if dp[c - d] >= 0 then
              local s = dp[c - d] + v
              if s > dp[c] then
                dp[c] = s
              end
            end
          end
        end
      end
      for c = 0, cap do
        if dp[c] >= seuil then
          return true
        end
      end
      return false
    end,
    _honore = function(self, j, seuil, pieces)
      local vals
      do
        local _accum_0 = { }
        local _len_0 = 1
        local _list_0 = self.capturees[j]
        for _index_0 = 1, #_list_0 do
          local v = _list_0[_index_0]
          _accum_0[_len_0] = v
          _len_0 = _len_0 + 1
        end
        vals = _accum_0
      end
      sort(vals, function(a, b)
        return a > b
      end)
      local s = 0
      local n = #vals
      if pieces < n then
        n = pieces
      end
      for k = 1, n do
        s = s + vals[k]
      end
      return s >= seuil
    end,
    _honore_lite = function(self, j, seuil, chiffres, pieces)
      local capd = chiffres
      local capp = pieces
      local dp = { }
      for k = 0, capp do
        dp[k] = { }
        for c = 0, capd do
          dp[k][c] = -1
        end
      end
      dp[0][0] = 0
      local _list_0 = self.capturees[j]
      for _index_0 = 1, #_list_0 do
        local _continue_0 = false
        repeat
          local v = _list_0[_index_0]
          local d = #tostring(v)
          if d > capd then
            _continue_0 = true
            break
          end
          for k = capp, 1, -1 do
            for c = capd, d, -1 do
              if dp[k - 1][c - d] >= 0 then
                local s = dp[k - 1][c - d] + v
                if s > dp[k][c] then
                  dp[k][c] = s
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
      for k = 0, capp do
        for c = 0, capd do
          if dp[k][c] >= seuil then
            return true
          end
        end
      end
      return false
    end,
    _types_quad = function(self, q)
      local tri = {
        {
          q[1],
          q[2],
          q[3]
        },
        {
          q[1],
          q[2],
          q[4]
        },
        {
          q[1],
          q[3],
          q[4]
        },
        {
          q[2],
          q[3],
          q[4]
        }
      }
      local _accum_0 = { }
      local _len_0 = 1
      for _index_0 = 1, #tri do
        local t = tri[_index_0]
        _accum_0[_len_0] = types_progression(t[1][3], t[2][3], t[3][3])
        _len_0 = _len_0 + 1
      end
      return _accum_0
    end,
    _superieure_quad = function(self, q)
      local ts = self:_types_quad(q)
      for i = 1, 4 do
        for k = i + 1, 4 do
          local _list_0 = ts[i]
          for _index_0 = 1, #_list_0 do
            local t1 = _list_0[_index_0]
            local _list_1 = ts[k]
            for _index_1 = 1, #_list_1 do
              local t2 = _list_1[_index_1]
              if t1 ~= t2 then
                return true
              end
            end
          end
        end
      end
      return false
    end,
    _excellentissima_quad = function(self, q)
      local ts = self:_types_quad(q)
      local combos = {
        {
          1,
          2,
          3
        },
        {
          1,
          2,
          4
        },
        {
          1,
          3,
          4
        },
        {
          2,
          3,
          4
        }
      }
      for _index_0 = 1, #combos do
        local combo = combos[_index_0]
        for _index_1 = 1, #PERMS3 do
          local perm = PERMS3[_index_1]
          local ok = true
          for k = 1, 3 do
            if not (contient_type(ts[combo[k]], TYPES3[perm[k]])) then
              ok = false
            end
          end
          if ok then
            return true
          end
        end
      end
      return false
    end,
    _progression_half = function(self, j, n, geometrie, mode)
      local ymin, ymax = 9, 16
      if j == NOIR then
        ymin, ymax = 1, 8
      end
      local pts = { }
      for i = 1, NCASES do
        local p = self.c[i]
        if p and p.couleur == j and YI[i] >= ymin and YI[i] <= ymax then
          pts[#pts + 1] = {
            XI[i],
            YI[i],
            valeur_piece(p)
          }
        end
      end
      if #pts < n then
        return false
      end
      if n == 3 then
        for a = 1, #pts - 2 do
          for b = a + 1, #pts - 1 do
            for c = b + 1, #pts do
              local tp = types_progression(pts[a][3], pts[b][3], pts[c][3])
              if #tp > 0 then
                if not (geometrie and not geometrie3(pts[a], pts[b], pts[c])) then
                  return true
                end
              end
            end
          end
        end
        return false
      end
      for a = 1, #pts - 3 do
        for b = a + 1, #pts - 2 do
          for c = b + 1, #pts - 1 do
            for d = c + 1, #pts do
              local _continue_0 = false
              repeat
                local quad = {
                  pts[a],
                  pts[b],
                  pts[c],
                  pts[d]
                }
                if geometrie and not geometrie4(quad) then
                  _continue_0 = true
                  break
                end
                if mode == "superieure" then
                  if self:_superieure_quad(quad) then
                    return true
                  end
                else
                  if self:_excellentissima_quad(quad) then
                    return true
                  end
                end
                _continue_0 = true
              until true
              if not _continue_0 then
                break
              end
            end
          end
        end
      end
      return false
    end,
    _condition_remplie = function(self, cle, p, j)
      local _exp_0 = cle
      if "bonis" == _exp_0 then
        return self:_somme_capturees(j) >= (p.seuil or 100)
      elseif "corpore" == _exp_0 then
        return #self.capturees[j] >= (p.seuil or 8)
      elseif "lite" == _exp_0 or "proces" == _exp_0 then
        return self:_lite(j, (p.seuil or 150), (p.chiffres or 4))
      elseif "honore" == _exp_0 then
        return self:_honore(j, (p.seuil or 100), (p.pieces or 2))
      elseif "honore_lite" == _exp_0 then
        return self:_honore_lite(j, (p.seuil or 100), (p.chiffres or 4), (p.pieces or 2))
      elseif "pyramide" == _exp_0 then
        return self.pyramide_capturee[j] == true
      elseif "magna" == _exp_0 then
        return self:_progression_half(j, 3, p.geometrie ~= false, "magna")
      elseif "superieure" == _exp_0 then
        return self:_progression_half(j, 4, p.geometrie ~= false, "superieure")
      elseif "excellentissima" == _exp_0 then
        return self:_progression_half(j, 4, p.geometrie ~= false, "excellentissima")
      else
        return false
      end
    end,
    _victoire_apres_tour = function(self, mover)
      for _index_0 = 1, #ORDRE_VICTOIRES do
        local cle = ORDRE_VICTOIRES[_index_0]
        local conf = self.victoires[cle]
        if conf then
          local p = conf
          if not (type(conf) == "table") then
            p = { }
          end
          if self:_condition_remplie(cle, p, mover) then
            return cle
          end
        end
      end
      return nil
    end,
    fin = function(self)
      local g = self._gagnant
      if g == "nul" then
        return 0
      end
      if g then
        return (g == self.trait and MAT or -MAT)
      end
      if self.sans_progres >= self.nul_apres then
        return 0
      end
      if not self.sans_verification and #self:coups() == 0 then
        return 0
      end
      return nil
    end,
    vainqueur = function(self)
      if self._gagnant then
        return self._gagnant
      end
      if self.sans_progres >= self.nul_apres then
        return "nul"
      end
      if not self.sans_verification and #self:coups() == 0 then
        return "nul"
      end
      return nil
    end,
    raison_fin = function(self)
      if self._gagnant then
        return self._raison_fin
      end
      if self.sans_progres >= self.nul_apres then
        return "nul"
      end
      if not self.sans_verification and #self:coups() == 0 then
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
      local _list_0 = (coup.victimes_avant or { })
      for _index_0 = 1, #_list_0 do
        local v = _list_0[_index_0]
        local p = self.c[idx(v.pos[1], v.pos[2])]
        s = s + (1000 + (p and valeur_piece(p) or 0))
      end
      local _list_1 = coup.victimes
      for _index_0 = 1, #_list_1 do
        local v = _list_1[_index_0]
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
    end,
    exporter = function(self)
      local L = {
        "rithmo1"
      }
      L[#L + 1] = "trait=" .. tostring(self.trait)
      L[#L + 1] = "nul=" .. tostring(self.nul_apres)
      L[#L + 1] = "sans=" .. tostring(self.sans_progres)
      L[#L + 1] = "gagnant=" .. tostring(self._gagnant or '')
      L[#L + 1] = "raison=" .. tostring(self._raison_fin or '')
      L[#L + 1] = "sansverif=" .. tostring(self.sans_verification and 1 or 0)
      L[#L + 1] = "victoires=" .. tostring(encode_victoires(self.victoires))
      local _list_0 = {
        BLANC,
        NOIR
      }
      for _index_0 = 1, #_list_0 do
        local j = _list_0[_index_0]
        local codes
        do
          local _accum_0 = { }
          local _len_0 = 1
          local _list_1 = self.reserve[j]
          for _index_1 = 1, #_list_1 do
            local p = _list_1[_index_1]
            _accum_0[_len_0] = encode_piece(p)
            _len_0 = _len_0 + 1
          end
          codes = _accum_0
        end
        local caps
        do
          local _accum_0 = { }
          local _len_0 = 1
          local _list_1 = self.capturees[j]
          for _index_1 = 1, #_list_1 do
            local v = _list_1[_index_1]
            _accum_0[_len_0] = tostring(v)
            _len_0 = _len_0 + 1
          end
          caps = _accum_0
        end
        L[#L + 1] = "reserve" .. tostring(j) .. "=" .. tostring(concat(codes, ','))
        L[#L + 1] = "capturees" .. tostring(j) .. "=" .. tostring(concat(caps, ','))
        L[#L + 1] = "pyramide" .. tostring(j) .. "=" .. tostring(self.pyramide_capturee[j] and 1 or 0)
      end
      for y = 1, ROWS do
        local row = { }
        for x = 1, COLS do
          local p = self.c[idx(x, y)]
          row[#row + 1] = p and encode_piece(p) or "."
        end
        L[#L + 1] = "b" .. tostring(y) .. "=" .. tostring(concat(row, ' '))
      end
      return concat(L, "\n")
    end
  }
  return _with_0
end
