local abs, floor, log, max, min
do
  local _obj_0 = math
  abs, floor, log, max, min = _obj_0.abs, _obj_0.floor, _obj_0.log, _obj_0.max, _obj_0.min
end
local insert, remove
do
  local _obj_0 = table
  insert, remove = _obj_0.insert, _obj_0.remove
end
local split
split = function(str, div)
  if not (str) then
    return { }
  end
  local _accum_0 = { }
  local _len_0 = 1
  for p in (str .. div):gmatch("(.-)" .. div) do
    _accum_0[_len_0] = p
    _len_0 = _len_0 + 1
  end
  return _accum_0
end
local BLANC, NOIR = "blanc", "noir"
local PYRAMIDE_NOIRE_COMPOSANTS = {
  "NR1",
  "NR4",
  "NT9",
  "NT16",
  "NC25",
  "NC36"
}
local PYRAMIDE_BLANCHE_COMPOSANTS = {
  "BR16",
  "BT25",
  "BT36",
  "BC49",
  "BC64"
}
local row
row = function(self)
  local l
  do
    local _accum_0 = { }
    local _len_0 = 1
    for c in self:gmatch("([^,]*),?") do
      _accum_0[_len_0] = c:match("^%s*(%S*)%s*%s?")
      _len_0 = _len_0 + 1
    end
    l = _accum_0
  end
  remove(l)
  return l
end
local csv
csv = function(self)
  local _accum_0 = { }
  local _len_0 = 1
  for l in self:gmatch("([^\n]+)") do
    _accum_0[_len_0] = row(l)
    _len_0 = _len_0 + 1
  end
  return _accum_0
end
local read
read = function(self)
  if self then
    local r = self:read("*a")
    return self:close() and r
  end
end
local path = debug.getinfo(1, "S").source:match("^@?(.*)/")
local DISPOSITION_INITIALE = csv(read(io.open(tostring(path) .. "/rithmomachia.csv")))
local formes = {
  "carre",
  "triangle",
  "rond",
  "pyramide"
}
local pos_to_notation
pos_to_notation = function(x, y)
  local col = string.char(64 + x)
  return tostring(col) .. tostring(17 - y)
end
local notation_to_pos
notation_to_pos = function(notation)
  local col_char = notation:sub(1, 1)
  local row_str = notation:sub(2)
  local x = string.byte(col_char) - 64
  local y = 17 - tonumber(row_str)
  return {
    x,
    y
  }
end
local piece_notation
piece_notation = function(piece)
  if not (piece) then
    return "?"
  end
  local forme_abbr = {
    ["carre"] = "C",
    ["triangle"] = "T",
    ["rond"] = "R",
    ["pyramide"] = "P"
  }
  local abbr = piece.forme and forme_abbr[piece.forme] or "?"
  return tostring(abbr) .. tostring(piece:get_valeur())
end
local diff
diff = function(a, v)
  assert(a and v, "diff: a et v doivent être définis: " .. tostring(a) .. ", " .. tostring(v))
  return abs(a[1] - v[1]), abs(a[2] - v[2])
end
local get_forme_code
get_forme_code = function(self)
  for _index_0 = 1, #formes do
    local f = formes[_index_0]
    if f == self then
      return f:sub(1, 1):upper()
    end
  end
  return error("Forme inconnue: " .. tostring(self))
end
local parse_piece
parse_piece = function(code)
  if not code or code == "" or code == "." then
    return nil
  end
  code = code:upper()
  if code:find("|") then
    local couleur = code:find("B") and BLANC or NOIR
    return "pyramide", couleur, nil, code
  end
  local valeur = code:match("%d+")
  local couleur = code:find("B") and BLANC or NOIR
  for _index_0 = 1, #formes do
    local f = formes[_index_0]
    if code:find(f:sub(1, 1):upper()) then
      return f, couleur, valeur, code
    end
  end
  return error("Pièce inconnue: " .. tostring(code))
end
local Piece
do
  local _class_0
  local _base_0 = {
    _mouvements_reguliers = { },
    _mouvements_irreguliers = { },
    coups_possibles = function(self)
      if self.jeu.mode_libre then
        local coups = { }
        for y = 1, self.jeu.rows do
          for x = 1, self.jeu.cols do
            if not (self.jeu:get_piece({
              x,
              y
            })) then
              insert(coups, {
                x,
                y
              })
            end
          end
        end
        return coups
      end
      local coups = { }
      local _list_0 = self:mouvements_reguliers()
      for _index_0 = 1, #_list_0 do
        local coup = _list_0[_index_0]
        if self:case_valide(coup[1], coup[2]) and not self.jeu:get_piece(coup) then
          insert(coups, coup)
        end
      end
      local _list_1 = self:mouvements_irreguliers()
      for _index_0 = 1, #_list_1 do
        local coup = _list_1[_index_0]
        if self:case_valide(coup[1], coup[2]) and not self.jeu:get_piece(coup) then
          insert(coups, coup)
        end
      end
      return coups
    end,
    coups_possibles_reguliers = function(self)
      local coups = { }
      local _list_0 = self:mouvements_reguliers()
      for _index_0 = 1, #_list_0 do
        local coup = _list_0[_index_0]
        if self:case_valide(coup[1], coup[2]) then
          insert(coups, coup)
        end
      end
      return coups
    end,
    case_valide = function(self, x, y)
      return x >= 1 and x <= self.jeu.cols and y >= 1 and y <= self.jeu.rows
    end,
    get_code = function(self)
      local couleur_code = self.couleur == BLANC and "B" or "N"
      local forme_code = get_forme_code(self.forme)
      return tostring(couleur_code) .. tostring(forme_code) .. tostring(self.valeur)
    end,
    get_valeur = function(self)
      return self.valeur
    end,
    to_s = function(self)
      local couleur_str = self.couleur == BLANC and "Blanc" or "Noir"
      local notation = piece_notation(self)
      local pos_notation = pos_to_notation(self[1], self[2])
      return tostring(notation) .. "(" .. tostring(pos_notation) .. ")"
    end,
    chemin_libre = function(self, depart, arrivee)
      if not depart[1] then
        return true
      end
      local dx = depart[1] > arrivee[1] and -1 or (depart[1] < arrivee[1] and 1 or 0)
      local dy = depart[2] > arrivee[2] and -1 or (depart[2] < arrivee[2] and 1 or 0)
      local x, y = depart[1] + dx, depart[2] + dy
      while x ~= arrivee[1] or y ~= arrivee[2] do
        if self.jeu:get_piece({
          x,
          y
        }) then
          return false
        end
        x, y = x + dx, y + dy
      end
      return true
    end,
    mouvements_reguliers = function(self)
      local coups = { }
      local x, y
      x, y = self[1], self[2]
      local _list_0 = self._mouvements_reguliers
      for _index_0 = 1, #_list_0 do
        local _des_0 = _list_0[_index_0]
        local dx, dy
        dx, dy = _des_0[1], _des_0[2]
        local dest = {
          x + dx,
          y + dy
        }
        if self:chemin_libre({
          x,
          y
        }, dest) then
          insert(coups, dest)
        end
      end
      return coups
    end,
    mouvements_irreguliers = function(self)
      local x, y
      x, y = self[1], self[2]
      local _accum_0 = { }
      local _len_0 = 1
      local _list_0 = self._mouvements_irreguliers
      for _index_0 = 1, #_list_0 do
        local _des_0 = _list_0[_index_0]
        local dx, dy
        dx, dy = _des_0[1], _des_0[2]
        _accum_0[_len_0] = {
          x + dx,
          y + dy
        }
        _len_0 = _len_0 + 1
      end
      return _accum_0
    end,
    peut_atteindre = function(self, dest)
      local x, y
      x, y = dest[1], dest[2]
      local _list_0 = self:mouvements_reguliers()
      for _index_0 = 1, #_list_0 do
        local coup = _list_0[_index_0]
        if coup[1] == x and coup[2] == y then
          return "regulier"
        end
      end
      local _list_1 = self:mouvements_irreguliers()
      for _index_0 = 1, #_list_1 do
        local coup = _list_1[_index_0]
        if coup[1] == x and coup[2] == y then
          return "irregulier"
        end
      end
      return nil
    end,
    peut_theoriquement_atteindre = function(self, dest)
      local _x, _y
      _x, _y = self[1], self[2]
      local x, y
      x, y = dest[1], dest[2]
      if self._mouvements_reguliers then
        local _list_0 = self._mouvements_reguliers
        for _index_0 = 1, #_list_0 do
          local _des_0 = _list_0[_index_0]
          local dx, dy
          dx, dy = _des_0[1], _des_0[2]
          local nx, ny = _x + dx, _y + dy
          if nx == x and ny == y then
            return "regulier"
          end
        end
      end
      if self._mouvements_irreguliers then
        local _list_0 = self._mouvements_irreguliers
        for _index_0 = 1, #_list_0 do
          local _des_0 = _list_0[_index_0]
          local dx, dy
          dx, dy = _des_0[1], _des_0[2]
          local nx, ny = _x + dx, _y + dy
          if nx == x and ny == y then
            return "irregulier"
          end
        end
      end
      return nil
    end
  }
  _base_0.__index = _base_0
  _class_0 = setmetatable({
    __init = function(self, valeur, couleur, x, y, jeu)
      self.valeur, self.couleur, self.jeu = valeur, couleur, jeu
      self.forme = self.__class._forme
      self[1], self[2] = x, y
    end,
    __base = _base_0,
    __name = "Piece"
  }, {
    __index = _base_0,
    __call = function(cls, ...)
      local _self_0 = setmetatable({}, _base_0)
      cls.__init(_self_0, ...)
      return _self_0
    end
  })
  _base_0.__class = _class_0
  Piece = _class_0
end
local Rond
do
  local _class_0
  local _parent_0 = Piece
  local _base_0 = {
    _forme = "rond",
    _mouvements_reguliers = {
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
    _mouvements_irreguliers = { }
  }
  _base_0.__index = _base_0
  setmetatable(_base_0, _parent_0.__base)
  _class_0 = setmetatable({
    __init = function(self, ...)
      return _class_0.__parent.__init(self, ...)
    end,
    __base = _base_0,
    __name = "Rond",
    __parent = _parent_0
  }, {
    __index = function(cls, name)
      local val = rawget(_base_0, name)
      if val == nil then
        local parent = rawget(cls, "__parent")
        if parent then
          return parent[name]
        end
      else
        return val
      end
    end,
    __call = function(cls, ...)
      local _self_0 = setmetatable({}, _base_0)
      cls.__init(_self_0, ...)
      return _self_0
    end
  })
  _base_0.__class = _class_0
  if _parent_0.__inherited then
    _parent_0.__inherited(_parent_0, _class_0)
  end
  Rond = _class_0
end
local Triangle
do
  local _class_0
  local _parent_0 = Piece
  local _base_0 = {
    _forme = "triangle",
    _mouvements_reguliers = {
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
    _mouvements_irreguliers = {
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
    }
  }
  _base_0.__index = _base_0
  setmetatable(_base_0, _parent_0.__base)
  _class_0 = setmetatable({
    __init = function(self, ...)
      return _class_0.__parent.__init(self, ...)
    end,
    __base = _base_0,
    __name = "Triangle",
    __parent = _parent_0
  }, {
    __index = function(cls, name)
      local val = rawget(_base_0, name)
      if val == nil then
        local parent = rawget(cls, "__parent")
        if parent then
          return parent[name]
        end
      else
        return val
      end
    end,
    __call = function(cls, ...)
      local _self_0 = setmetatable({}, _base_0)
      cls.__init(_self_0, ...)
      return _self_0
    end
  })
  _base_0.__class = _class_0
  if _parent_0.__inherited then
    _parent_0.__inherited(_parent_0, _class_0)
  end
  Triangle = _class_0
end
local Carre
do
  local _class_0
  local _parent_0 = Piece
  local _base_0 = {
    _forme = "carre",
    _mouvements_reguliers = {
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
    },
    _mouvements_irreguliers = {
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
  _base_0.__index = _base_0
  setmetatable(_base_0, _parent_0.__base)
  _class_0 = setmetatable({
    __init = function(self, ...)
      return _class_0.__parent.__init(self, ...)
    end,
    __base = _base_0,
    __name = "Carre",
    __parent = _parent_0
  }, {
    __index = function(cls, name)
      local val = rawget(_base_0, name)
      if val == nil then
        local parent = rawget(cls, "__parent")
        if parent then
          return parent[name]
        end
      else
        return val
      end
    end,
    __call = function(cls, ...)
      local _self_0 = setmetatable({}, _base_0)
      cls.__init(_self_0, ...)
      return _self_0
    end
  })
  _base_0.__class = _class_0
  if _parent_0.__inherited then
    _parent_0.__inherited(_parent_0, _class_0)
  end
  Carre = _class_0
end
local mouvements_
mouvements_ = function(typ)
  local fn = "mouvements_" .. tostring(typ)
  return function(self, plateau)
    local coups_set = { }
    local _list_0 = self.etages
    for _index_0 = 1, #_list_0 do
      local etage = _list_0[_index_0]
      if etage then
        etage[1], etage[2] = self[1], self[2]
        local _list_1 = etage[fn](etage, plateau)
        for _index_1 = 1, #_list_1 do
          local coup = _list_1[_index_1]
          coups_set[tostring(coup[1]) .. "," .. tostring(coup[2])] = coup
        end
      end
    end
    local _accum_0 = { }
    local _len_0 = 1
    for _, coup in pairs(coups_set) do
      _accum_0[_len_0] = coup
      _len_0 = _len_0 + 1
    end
    return _accum_0
  end
end
local Pyramide
do
  local _class_0
  local _parent_0 = Piece
  local _base_0 = {
    _forme = "pyramide",
    get_etages = function(self)
      return self.etages
    end,
    get_composants = function(self)
      local codes = { }
      local _list_0 = self.etages
      for _index_0 = 1, #_list_0 do
        local etage = _list_0[_index_0]
        if etage then
          local couleur_code = etage.couleur == BLANC and "B" or "N"
          local forme_code = get_forme_code(etage.forme)
          insert(codes, tostring(couleur_code) .. tostring(forme_code) .. tostring(etage:get_valeur()))
        end
      end
      return codes
    end,
    get_code = function(self)
      local couleur_code = self.couleur == BLANC and "B" or "N"
      local composants_str = table.concat(self:get_composants(), "|")
      return tostring(couleur_code) .. "P|" .. tostring(composants_str)
    end,
    get_valeur = function(self)
      local total = 0
      local _list_0 = self.etages
      for _index_0 = 1, #_list_0 do
        local etage = _list_0[_index_0]
        if etage then
          total = total + (tonumber(etage:get_valeur()) or 0)
        end
      end
      return total
    end,
    retirer_etage = function(self, index)
      if index < 1 or index > #self.etages then
        return nil
      end
      local etage = table.remove(self.etages, index)
      return etage
    end,
    mouvements_reguliers = mouvements_("reguliers"),
    mouvements_irreguliers = mouvements_("irreguliers"),
    peut_theoriquement_atteindre = function(self, dest)
      local _list_0 = self.etages
      for _index_0 = 1, #_list_0 do
        local etage = _list_0[_index_0]
        if etage then
          if etage:peut_theoriquement_atteindre(dest) then
            return true
          end
        end
      end
    end
  }
  _base_0.__index = _base_0
  setmetatable(_base_0, _parent_0.__base)
  _class_0 = setmetatable({
    __init = function(self, couleur, x, y, composants_codes, jeu)
      self.couleur, self.jeu = couleur, jeu
      self.forme = self.__class._forme
      self[1], self[2] = x, y
      self.etages = { }
      for _index_0 = 1, #composants_codes do
        local code = composants_codes[_index_0]
        if type(code) == "string" and code ~= "" then
          local forme, valeur
          forme, couleur, valeur = parse_piece(code)
          if forme then
            local etage = self.jeu:creer_piece(valeur, forme, couleur, x, y, nil)
            if etage then
              insert(self.etages, etage)
            end
          end
        end
      end
    end,
    __base = _base_0,
    __name = "Pyramide",
    __parent = _parent_0
  }, {
    __index = function(cls, name)
      local val = rawget(_base_0, name)
      if val == nil then
        local parent = rawget(cls, "__parent")
        if parent then
          return parent[name]
        end
      else
        return val
      end
    end,
    __call = function(cls, ...)
      local _self_0 = setmetatable({}, _base_0)
      cls.__init(_self_0, ...)
      return _self_0
    end
  })
  _base_0.__class = _class_0
  if _parent_0.__inherited then
    _parent_0.__inherited(_parent_0, _class_0)
  end
  Pyramide = _class_0
end
local Rithmomachia
do
  local _class_0
  local _base_0 = {
    creer_piece = function(self, valeur, forme, couleur, x, y, composants)
      local _exp_0 = forme
      if "rond" == _exp_0 then
        return Rond(valeur, couleur, x, y, self)
      elseif "triangle" == _exp_0 then
        return Triangle(valeur, couleur, x, y, self)
      elseif "carre" == _exp_0 then
        return Carre(valeur, couleur, x, y, self)
      elseif "pyramide" == _exp_0 then
        if composants then
          return Pyramide(couleur, x, y, composants, self)
        else
          return Pyramide(couleur, x, y, {
            valeur
          }, self)
        end
      else
        return error("Forme de pièce inconnue: " .. tostring(forme))
      end
    end,
    initialiser = function(self)
      self.rows = #DISPOSITION_INITIALE
      self.cols = #DISPOSITION_INITIALE[1]
      self.plateau = { }
      for y = 1, self.rows do
        self.plateau[y] = { }
        for x = 1, self.cols do
          self.plateau[y][x] = nil
        end
      end
      self.joueur_actuel = NOIR
      self.historique = { }
      self.index_historique = 0
      self.max_historique = 1000
      self.piece_selectionnee = nil
      self.piece_en_reserve = false
      self.etat = "selection"
      self.victimes_selectionnees = { }
      self.cases_liberees = { }
      self.reserve = {
        [BLANC] = { },
        [NOIR] = { }
      }
      self.captures_temporaires = { }
      self.a_fait_capture_avant = false
      self.mode_libre = false
      self:placer_pieces()
      insert(self.historique, self:serialiser_etat())
      self.index_historique = 1
    end,
    placer_pieces = function(self)
      for y, ligne in ipairs(DISPOSITION_INITIALE) do
        for x, code in ipairs(ligne) do
          if code and code ~= "" then
            local forme, couleur, valeur = parse_piece(code)
            if forme then
              local composants = nil
              if forme == "pyramide" then
                if not code:find("|") then
                  if couleur == NOIR then
                    code = "NP|" .. table.concat(PYRAMIDE_NOIRE_COMPOSANTS, "|")
                  else
                    code = "BP|" .. table.concat(PYRAMIDE_BLANCHE_COMPOSANTS, "|")
                  end
                end
                local parties
                do
                  local _accum_0 = { }
                  local _len_0 = 1
                  for p in code:gmatch("[^|]+") do
                    _accum_0[_len_0] = p
                    _len_0 = _len_0 + 1
                  end
                  parties = _accum_0
                end
                do
                  local _accum_0 = { }
                  local _len_0 = 1
                  for i = 2, #parties do
                    _accum_0[_len_0] = parties[i]
                    _len_0 = _len_0 + 1
                  end
                  composants = _accum_0
                end
              end
              self.plateau[y][x] = self:creer_piece(valeur, forme, couleur, x, y, composants)
            end
          end
        end
      end
    end,
    serialiser_etat = function(self)
      local plateau_codes = { }
      for y = 1, self.rows do
        local ligne = { }
        for x = 1, self.cols do
          local piece = self.plateau[y][x]
          if piece then
            insert(ligne, piece:get_code())
          else
            insert(ligne, "")
          end
        end
        insert(plateau_codes, table.concat(ligne, ","))
      end
      local reserve_blanc_codes = { }
      local _list_0 = self.reserve[BLANC]
      for _index_0 = 1, #_list_0 do
        local piece = _list_0[_index_0]
        insert(reserve_blanc_codes, piece:get_code())
      end
      local reserve_noir_codes = { }
      local _list_1 = self.reserve[NOIR]
      for _index_0 = 1, #_list_1 do
        local piece = _list_1[_index_0]
        insert(reserve_noir_codes, piece:get_code())
      end
      return {
        joueur_actuel = self.joueur_actuel,
        plateau_codes = plateau_codes,
        reserve_blanc_codes = reserve_blanc_codes,
        reserve_noir_codes = reserve_noir_codes
      }
    end,
    deserialiser_etat = function(self, etat)
      self.joueur_actuel = etat.joueur_actuel
      self.plateau = { }
      local num_lignes_plateau = #etat.plateau_codes
      self.rows = num_lignes_plateau
      self.cols = 0
      for y = 1, num_lignes_plateau do
        self.plateau[y] = { }
        local ligne_str = etat.plateau_codes[y]
        if ligne_str then
          local x = 1
          local codes = split(ligne_str, ",")
          self.cols = max(self.cols, #codes)
          for _index_0 = 1, #codes do
            local code = codes[_index_0]
            if code and code ~= "" then
              local forme, couleur, valeur = parse_piece(code)
              if forme then
                local composants = nil
                if forme == "pyramide" then
                  local parties
                  do
                    local _accum_0 = { }
                    local _len_0 = 1
                    for p in code:gmatch("[^|]+") do
                      _accum_0[_len_0] = p
                      _len_0 = _len_0 + 1
                    end
                    parties = _accum_0
                  end
                  do
                    local _accum_0 = { }
                    local _len_0 = 1
                    for i = 2, #parties do
                      _accum_0[_len_0] = parties[i]
                      _len_0 = _len_0 + 1
                    end
                    composants = _accum_0
                  end
                end
                self.plateau[y][x] = self:creer_piece(valeur, forme, couleur, x, y, composants)
              end
            end
            x = x + 1
          end
        end
      end
      self.reserve = {
        [BLANC] = { },
        [NOIR] = { }
      }
      local _list_0 = etat.reserve_blanc_codes
      for _index_0 = 1, #_list_0 do
        local code = _list_0[_index_0]
        if code and code ~= "" then
          local forme, couleur, valeur = parse_piece(code)
          if forme then
            local composants = nil
            if forme == "pyramide" then
              local parties
              do
                local _accum_0 = { }
                local _len_0 = 1
                for p in code:gmatch("[^|]+") do
                  _accum_0[_len_0] = p
                  _len_0 = _len_0 + 1
                end
                parties = _accum_0
              end
              do
                local _accum_0 = { }
                local _len_0 = 1
                for i = 2, #parties do
                  _accum_0[_len_0] = parties[i]
                  _len_0 = _len_0 + 1
                end
                composants = _accum_0
              end
            end
            local piece = self:creer_piece(valeur, forme, couleur, 0, 0, composants)
            insert(self.reserve[couleur], piece)
          end
        end
      end
      local _list_1 = etat.reserve_noir_codes
      for _index_0 = 1, #_list_1 do
        local code = _list_1[_index_0]
        if code and code ~= "" then
          local forme, couleur, valeur = parse_piece(code)
          if forme then
            local composants = nil
            if forme == "pyramide" then
              local parties
              do
                local _accum_0 = { }
                local _len_0 = 1
                for p in code:gmatch("[^|]+") do
                  _accum_0[_len_0] = p
                  _len_0 = _len_0 + 1
                end
                parties = _accum_0
              end
              do
                local _accum_0 = { }
                local _len_0 = 1
                for i = 2, #parties do
                  _accum_0[_len_0] = parties[i]
                  _len_0 = _len_0 + 1
                end
                composants = _accum_0
              end
            end
            local piece = self:creer_piece(valeur, forme, couleur, 0, 0, composants)
            insert(self.reserve[couleur], piece)
          end
        end
      end
    end,
    sauvegarder_etat_historique = function(self)
      if self.index_historique < #self.historique then
        for i = #self.historique, self.index_historique + 1, -1 do
          table.remove(self.historique, i)
        end
      end
      insert(self.historique, self:serialiser_etat())
      self.index_historique = #self.historique
      if self.index_historique > self.max_historique then
        table.remove(self.historique, 1)
        self.index_historique = self.max_historique
      end
    end,
    aller_coup_arriere = function(self)
      if self.index_historique <= 1 then
        return false
      end
      self.index_historique = self.index_historique - 1
      self:deserialiser_etat(self.historique[self.index_historique])
      self.etat = "selection"
      self.piece_selectionnee = nil
      self.cases_liberees = { }
      self.captures_temporaires = { }
      self.a_fait_capture_avant = false
      return true
    end,
    aller_coup_avant = function(self)
      if self.index_historique >= #self.historique then
        return false
      end
      self.index_historique = self.index_historique + 1
      self:deserialiser_etat(self.historique[self.index_historique])
      self.etat = "selection"
      self.piece_selectionnee = nil
      self.cases_liberees = { }
      self.captures_temporaires = { }
      self.a_fait_capture_avant = false
      return true
    end,
    get_info_historique = function(self)
      return {
        coup_actuel = self.index_historique - 1,
        total_coups = #self.historique - 1,
        peut_aller_arriere = self.index_historique > 1,
        peut_aller_avant = self.index_historique < #self.historique
      }
    end,
    sauvegarder = function(self)
      local DataStorage = require("datastorage")
      local sav_path = tostring(DataStorage:getDataDir()) .. "/rithmomachie.sav.zst"
      local lignes = { }
      insert(lignes, self.joueur_actuel)
      insert(lignes, tostring(self.index_historique) .. "," .. tostring(#self.historique))
      for i, etat in ipairs(self.historique) do
        local parties = {
          etat.joueur_actuel
        }
        local _list_0 = etat.plateau_codes
        for _index_0 = 1, #_list_0 do
          local plateau_code = _list_0[_index_0]
          insert(parties, plateau_code)
        end
        insert(parties, table.concat(etat.reserve_blanc_codes, ","))
        insert(parties, table.concat(etat.reserve_noir_codes, ","))
        insert(lignes, table.concat(parties, ";"))
      end
      local contenu = table.concat(lignes, "\n")
      local ffi = require("ffi")
      local zstd = require("ffi/zstd")
      local cbuff, clen = zstd.zstd_compress(contenu, #contenu)
      local f = io.open(sav_path, "wb")
      if f then
        f:write(ffi.string(cbuff, clen))
        f:close()
      end
      return ffi.C.free(cbuff)
    end,
    charger = function(self)
      local DataStorage = require("datastorage")
      local sav_path = tostring(DataStorage:getDataDir()) .. "/rithmomachie.sav.zst"
      local f = io.open(sav_path, "rb")
      if not (f) then
        return self:initialiser()
      end
      local compressed = f:read("*a")
      f:close()
      if not compressed or #compressed == 0 then
        return self:initialiser()
      end
      local ffi = require("ffi")
      local zstd = require("ffi/zstd")
      local buff, ulen = zstd.zstd_uncompress(compressed, #compressed)
      local contenu = ffi.string(buff, ulen)
      ffi.C.free(buff)
      local lignes
      do
        local _accum_0 = { }
        local _len_0 = 1
        for l in contenu:gmatch("[^\n]+") do
          _accum_0[_len_0] = l
          _len_0 = _len_0 + 1
        end
        lignes = _accum_0
      end
      if #lignes < 2 then
        return self:initialiser()
      end
      local joueur_str = lignes[1]
      self.joueur_actuel = (joueur_str == NOIR and NOIR) or (joueur_str == BLANC and BLANC) or NOIR
      local historique_info = lignes[2]
      local num_historique
      if historique_info and historique_info ~= "" then
        local parts
        do
          local _accum_0 = { }
          local _len_0 = 1
          for p in historique_info:gmatch("[^,]+") do
            _accum_0[_len_0] = p
            _len_0 = _len_0 + 1
          end
          parts = _accum_0
        end
        self.index_historique = tonumber(parts[1]) or 0
        num_historique = tonumber(parts[2]) or 0
      else
        self.index_historique = 0
        num_historique = 0
      end
      self.historique = { }
      for i = 1, num_historique do
        local ligne = lignes[2 + i]
        if ligne then
          local parties = split(ligne, ";")
          if #parties >= 3 then
            local reserve_noir_str = parties[#parties]
            local reserve_blanc_str = parties[#parties - 1]
            local plateau_codes = { }
            for j = 2, #parties - 2 do
              insert(plateau_codes, parties[j])
            end
            local etat = {
              joueur_actuel = parties[1],
              plateau_codes = plateau_codes,
              reserve_blanc_codes = reserve_blanc_str ~= "" and split(reserve_blanc_str, ",") or { },
              reserve_noir_codes = reserve_noir_str ~= "" and split(reserve_noir_str, ",") or { }
            }
            insert(self.historique, etat)
          end
        end
      end
      if #self.historique > 0 and self.index_historique >= 1 and self.index_historique <= #self.historique then
        self:deserialiser_etat(self.historique[self.index_historique])
      else
        return self:initialiser()
      end
      self.piece_selectionnee = nil
      self.etat = "selection"
      self.victimes_selectionnees = { }
      self.cases_liberees = { }
    end,
    get_piece = function(self, pos)
      local x, y
      x, y = pos[1], pos[2]
      if x < 1 or x > self.cols or y < 1 or y > self.rows then
        return nil
      end
      return self.plateau[y][x]
    end,
    selectionner = function(self, pos)
      local piece = self:get_piece(pos)
      if piece and piece.couleur == self.joueur_actuel then
        if self.piece_selectionnee and self.piece_selectionnee[1] == pos[1] and self.piece_selectionnee[2] == pos[2] then
          self.piece_selectionnee = nil
        else
          self.piece_selectionnee = piece
        end
        return self.piece_selectionnee
      end
      self.piece_selectionnee = nil
      return nil
    end,
    est_selectionnee = function(self, pos)
      if not (self.piece_selectionnee) then
        return false
      end
      return self.piece_selectionnee[1] == pos[1] and self.piece_selectionnee[2] == pos[2]
    end,
    est_a = function(self, pos, x, y)
      local px, py
      px, py = pos[1], pos[2]
      return (px == x and py == y), px - x, py - y
    end,
    coups_possibles = function(self, pos)
      local piece = self:get_piece(pos)
      if not (piece) then
        return { }
      end
      return piece:coups_possibles(self)
    end,
    capture_rencontre = function(self, a, v)
      local reach = a:peut_theoriquement_atteindre(v)
      local a_val = a:get_valeur()
      local v_val = v:get_valeur()
      local a_notation = piece_notation(a)
      local v_notation = piece_notation(v)
      local result = reach == "regulier" and a_val == v_val
      if reach and a_val and v_val then
        print("    [RENCONTRE] " .. tostring(a_notation) .. "(" .. tostring(a_val) .. ") vs " .. tostring(v_notation) .. "(" .. tostring(v_val) .. "): reach=" .. tostring(reach) .. ", égal=" .. tostring(a_val == v_val) .. " → " .. tostring(result))
      end
      return result
    end,
    capture_assaut = function(self, a, v)
      local dx, dy = diff(a, v)
      print("    [ASSAUT] Différence dx=" .. tostring(dx) .. ", dy=" .. tostring(dy) .. ", " .. tostring(a[1]) .. ", " .. tostring(a[2]) .. ", " .. tostring(v[1]) .. ", " .. tostring(v[2]))
      do
        local distance = dx and (dx == 0 and dy - 1 or (dy == 0 or dy == dx) and dx - 1)
        if distance then
          local _a, _v = a:get_valeur(), v:get_valeur()
          print(distance, min(_a, _v), max(_a, _v))
          return distance * min(_a, _v) == max(_a, _v)
        end
      end
    end,
    capture_puissance = function(self, a, v)
      if a:peut_theoriquement_atteindre(v) == "regulier" then
        local _a, _v = a:get_valeur(), v:get_valeur()
        local puissance = log(max(_a, _v), min(_a, _v))
        return puissance == floor(puissance)
      end
    end,
    capture = function(self, attaquant, victime)
      if attaquant.couleur == victime.couleur then
        return false
      end
      local attaquant_notation = piece_notation(attaquant)
      local victime_notation = piece_notation(victime)
      if attaquant.forme == "pyramide" then
        print("[CAPTURE DEBUG] Pyramide " .. tostring(attaquant_notation) .. " attaque " .. tostring(victime_notation))
        for i, etage in ipairs(attaquant:get_etages()) do
          if etage then
            local etage_notation = piece_notation(etage)
            print("  [ETAGE " .. tostring(i) .. "] " .. tostring(etage_notation) .. " teste capture...")
            if self:capture(etage, victime) then
              print("    ✓ " .. tostring(etage_notation) .. " peut capturer " .. tostring(victime_notation))
              return true
            end
          end
        end
        print("  ✗ Aucun étage de " .. tostring(attaquant_notation) .. " ne peut capturer " .. tostring(victime_notation))
        return false
      end
      if victime.forme == "pyramide" then
        print("[CAPTURE DEBUG] " .. tostring(attaquant_notation) .. " attaque Pyramide " .. tostring(victime_notation))
        for i, etage in ipairs(victime:get_etages()) do
          if etage then
            local etage_notation = piece_notation(etage)
            print("  [ETAGE " .. tostring(i) .. "] teste si " .. tostring(attaquant_notation) .. " peut capturer " .. tostring(etage_notation) .. "...")
            if self:capture(attaquant, etage) then
              print("    ✓ " .. tostring(attaquant_notation) .. " capture étage " .. tostring(etage_notation))
              return etage
            end
          end
        end
        print("  ✗ " .. tostring(attaquant_notation) .. " ne peut capturer aucun étage de " .. tostring(victime_notation))
        return false
      end
      print("[CAPTURE DEBUG] " .. tostring(attaquant_notation) .. " vs " .. tostring(victime_notation))
      if self:capture_rencontre(attaquant, victime) then
        print("  ✓ Capture par rencontre")
        return true
      end
      if self:capture_assaut(attaquant, victime) then
        print("  ✓ Capture par assaut")
        return true
      end
      if self:capture_puissance(attaquant, victime) then
        print("  ✓ Capture par puissance")
        return true
      end
      print("  ✗ Aucune capture possible")
      return false
    end,
    get_victimes_adjacentes = function(self, pos)
      local attaquant = self:get_piece(pos)
      if not (attaquant) then
        return { }
      end
      local victimes = { }
      local x, y
      x, y = pos[1], pos[2]
      local _list_0 = {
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
      for _index_0 = 1, #_list_0 do
        local _des_0 = _list_0[_index_0]
        local dx, dy
        dx, dy = _des_0[1], _des_0[2]
        local nx, ny = x, y
        while nx >= 1 and nx <= self.cols and ny >= 1 and ny <= self.rows do
          nx, ny = nx + dx, ny + dy
          local victime = self:get_piece({
            nx,
            ny
          })
          if victime then
            local resultat_capture = self:capture(attaquant, victime)
            if resultat_capture then
              insert(victimes, {
                pos = {
                  nx,
                  ny
                },
                piece = victime,
                etage_pris = resultat_capture ~= true and resultat_capture or nil
              })
            end
          end
          if dx ~= 0 and dy ~= 0 then
            break
          end
        end
      end
      return victimes
    end,
    enlever_piece = function(self, pos, etage_specifique)
      local x, y
      x, y = pos[1], pos[2]
      local victime = self:get_piece(pos)
      if not (victime) then
        return false
      end
      local capteur_couleur = self.joueur_actuel
      local pieces_a_retourner = { }
      if etage_specifique then
        if victime.forme == "pyramide" then
          for i, etage in ipairs(victime.etages) do
            if etage == etage_specifique then
              local removed = table.remove(victime.etages, i)
              if removed then
                removed.couleur = capteur_couleur
                insert(pieces_a_retourner, removed)
              end
              break
            end
          end
          if #victime.etages == 0 then
            self.plateau[y][x] = nil
          end
        end
        return pieces_a_retourner[1] or false
      end
      if victime.forme == "pyramide" then
        local _list_0 = victime.etages
        for _index_0 = 1, #_list_0 do
          local etage = _list_0[_index_0]
          if etage then
            etage.couleur = capteur_couleur
            insert(pieces_a_retourner, etage)
          end
        end
        self.plateau[y][x] = nil
      else
        victime.couleur = capteur_couleur
        insert(pieces_a_retourner, victime)
        self.plateau[y][x] = nil
      end
      for _index_0 = 1, #pieces_a_retourner do
        local piece = pieces_a_retourner[_index_0]
        insert(self.reserve[capteur_couleur], piece)
      end
      insert(self.cases_liberees, pos)
      return pieces_a_retourner[1] or true
    end,
    enlever_victimes_apres_mouvement = function(self, pos)
      local victimes = self:get_victimes_adjacentes(pos)
      for _index_0 = 1, #victimes do
        local victime_info = victimes[_index_0]
        self:enlever_piece(victime_info.pos)
      end
      self.etat = "selection"
    end,
    capture_piece = function(self, victime, pos)
      local x, y
      x, y = pos[1], pos[2]
      if victime.forme == "pyramide" then
        victime:retirer_etage(#victime.etages)
        if #victime.etages == 0 then
          self.plateau[y][x] = nil
        end
      else
        self.plateau[y][x] = nil
      end
    end,
    check_and_execute_captures = function(self, pos)
      local attaquant = self:get_piece(pos)
      if not (attaquant) then
        return 
      end
      local x, y
      x, y = pos[1], pos[2]
      local _list_0 = {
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
      for _index_0 = 1, #_list_0 do
        local _des_0 = _list_0[_index_0]
        local dx, dy
        dx, dy = _des_0[1], _des_0[2]
        local nx, ny = x + dx, y + dy
        if nx >= 1 and nx <= self.cols and ny >= 1 and ny <= self.rows then
          local victime = self:get_piece({
            nx,
            ny
          })
          if victime and self:capture(attaquant, victime) then
            self:capture_piece(victime, {
              nx,
              ny
            })
          end
        end
      end
    end,
    deplacer = function(self, start, dest)
      local x1, y1
      x1, y1 = start[1], start[2]
      local x2, y2
      x2, y2 = dest[1], dest[2]
      local piece = self.plateau[y1][x1]
      if not (piece) then
        return false
      end
      piece[1], piece[2] = x2, y2
      self.plateau[y2][x2], self.plateau[y1][x1] = piece, nil
      self.etat = "capture_apres"
      self.piece_selectionnee = piece
      self:sauvegarder()
      return true
    end,
    introduire_piece_reserve = function(self, piece, dest)
      local x, y
      x, y = dest[1], dest[2]
      local couleur = piece.couleur
      if couleur == BLANC and y ~= 1 then
        return false
      end
      if couleur == NOIR and y ~= 16 then
        return false
      end
      if self:get_piece(dest) then
        return false
      end
      piece[1], piece[2] = x, y
      self.plateau[y][x] = piece
      local reserve = self.reserve[couleur]
      for i, p in ipairs(reserve) do
        if p == piece then
          remove(reserve, i)
          break
        end
      end
      self.etat = "capture_apres"
      self.piece_selectionnee = piece
      self:sauvegarder()
      return true
    end,
    finir_tour = function(self)
      local capteur_couleur = self.joueur_actuel
      local _list_0 = self.captures_temporaires
      for _index_0 = 1, #_list_0 do
        local capture_info = _list_0[_index_0]
        local piece = capture_info.piece
        local etage_pris = capture_info.etage_pris
        if etage_pris then
          etage_pris.couleur = capteur_couleur
          insert(self.reserve[capteur_couleur], etage_pris)
        elseif piece.forme == "pyramide" then
          local _list_1 = piece.etages
          for _index_1 = 1, #_list_1 do
            local etage = _list_1[_index_1]
            if etage then
              etage.couleur = capteur_couleur
              insert(self.reserve[capteur_couleur], etage)
            end
          end
        else
          piece.couleur = capteur_couleur
          insert(self.reserve[capteur_couleur], piece)
        end
      end
      self.etat = "selection"
      self.piece_selectionnee = nil
      self.piece_en_reserve = false
      self.victimes_selectionnees = { }
      self.cases_liberees = { }
      self.captures_temporaires = { }
      self.a_fait_capture_avant = false
      self.joueur_actuel = self.joueur_actuel == BLANC and NOIR or BLANC
      self:sauvegarder_etat_historique()
      self:sauvegarder()
      return true
    end
  }
  _base_0.__index = _base_0
  _class_0 = setmetatable({
    __init = function(self)
      return self:initialiser()
    end,
    __base = _base_0,
    __name = "Rithmomachia"
  }, {
    __index = _base_0,
    __call = function(cls, ...)
      local _self_0 = setmetatable({}, _base_0)
      cls.__init(_self_0, ...)
      return _self_0
    end
  })
  _base_0.__class = _class_0
  local self = _class_0
  self.pos_to_notation = function(x, y)
    return tostring(string.char(64 + x)) .. tostring(17 - y)
  end
  self.notation_to_pos = function(notation)
    local col_char = notation:sub(1, 1)
    local row_str = notation:sub(2)
    local x = string.byte(col_char) - 64
    local y = 17 - tonumber(row_str)
    return {
      x,
      y
    }
  end
  self.piece_notation = function(piece)
    if not (piece) then
      return "?"
    end
    local forme_abbr = {
      ["carre"] = "C",
      ["triangle"] = "T",
      ["rond"] = "R",
      ["pyramide"] = "P"
    }
    local abbr = piece.forme and forme_abbr[piece.forme] or "?"
    return tostring(abbr) .. tostring(piece:get_valeur())
  end
  Rithmomachia = _class_0
end
return Rithmomachia
