local open
open = io.open
local abs, max, min
do
  local _obj_0 = math
  abs, max, min = _obj_0.abs, _obj_0.max, _obj_0.min
end
local char
char = string.char
local concat, insert
do
  local _obj_0 = table
  concat, insert = _obj_0.concat, _obj_0.insert
end
local len, sub, unicode
do
  local _obj_0 = require(".bg_utf8")
  char, len, sub, unicode = _obj_0.char, _obj_0.len, _obj_0.sub, _obj_0.unicode
end
local unpack = unpack or table.unpack
local SAV
do
  local ok, DataStorage = pcall(require, "datastorage")
  SAV = ok and tostring(DataStorage:getDataDir()) .. "/chess.sav"
end
local rpairs
rpairs = function(self)
  local l = #self + 1
  local i = 0
  return function()
    i = i + 1
    if i < l then
      return i, self[l - i]
    end
  end
end
local blanc, blanche, noir, noire = 1, 1, 2, 2
local Mouvement
local plateau
do
  local _accum_0 = { }
  local _len_0 = 1
  for l in ([[♜♞♝♛♚♝♞♜
♟♟♟♟♟♟♟♟
□□□□□□□□
□□□□□□□□
□□□□□□□□
□□□□□□□□
♙♙♙♙♙♙♙♙
♖♘♗♕♔♗♘♖
]]):gmatch("[^\n]+") do
    _accum_0[_len_0] = l
    _len_0 = _len_0 + 1
  end
  plateau = _accum_0
end
local Position
do
  local _class_0
  local _base_0 = {
    __add = function(self, m)
      return Position({
        self[1] + m[1],
        self[2] + m[2]
      })
    end,
    __sub = function(self, p)
      return Mouvement(p, self)
    end,
    __eq = function(self, o)
      return self[1] == o[1] and self[2] == o[2]
    end,
    __tostring = function(self)
      return tostring(char(self[1] + 96)) .. tostring(#plateau + 1 - self[2])
    end
  }
  _base_0.__index = _base_0
  _class_0 = setmetatable({
    __init = function(self, coords)
      if coords.sub then
        self[2] = #plateau + 1 - tonumber(coords:sub(2, 2))
        self[1] = coords:sub(1, 1):byte() % 32
      else
        self[1], self[2] = coords[1], coords[2]
      end
    end,
    __base = _base_0,
    __name = "Position"
  }, {
    __index = _base_0,
    __call = function(cls, ...)
      local _self_0 = setmetatable({}, _base_0)
      cls.__init(_self_0, ...)
      return _self_0
    end
  })
  _base_0.__class = _class_0
  Position = _class_0
end
do
  local _class_0
  local _base_0 = {
    abs = function(self)
      local _a
      do
        local _accum_0 = { }
        local _len_0 = 1
        for _index_0 = 1, #self do
          local n = self[_index_0]
          _accum_0[_len_0] = abs(n)
          _len_0 = _len_0 + 1
        end
        _a = _accum_0
      end
      return min(unpack(_a)), max(unpack(_a))
    end,
    coef = function(self)
      if self:statique() then
        return -1
      end
      local a, b = self:abs()
      return a / b
    end,
    droit = function(self)
      return self:coef() == 0
    end,
    oblique = function(self)
      return self:coef() == 1
    end,
    statique = function(self)
      return self[0] == 0 and self[1] == 0
    end,
    symetrique = function(self)
      return setmetatable({
        self[1],
        -self[2]
      }, Mouvement.__base)
    end,
    __unm = function(self)
      return setmetatable({
        -self[1],
        -self[2]
      }, Mouvement.__base)
    end
  }
  _base_0.__index = _base_0
  _class_0 = setmetatable({
    __init = function(self, depart, arrivee, couleur)
      if tonumber(depart) then
        self[1], self[2] = depart, arrivee
      else
        self[1], self[2] = arrivee[1] - depart[1], arrivee[2] - depart[2]
      end
      if couleur == blanche then
        self[2] = -self[2]
      end
    end,
    __base = _base_0,
    __name = "Mouvement"
  }, {
    __index = _base_0,
    __call = function(cls, ...)
      local _self_0 = setmetatable({}, _base_0)
      cls.__init(_self_0, ...)
      return _self_0
    end
  })
  _base_0.__class = _class_0
  Mouvement = _class_0
end
local Piece
do
  local _class_0
  local _base_0 = {
    sym = "",
    autorise = nil,
    bouge = function(self)
      local _list_0 = self.plateau.historique
      for _index_0 = 1, #_list_0 do
        local coup = _list_0[_index_0]
        local cs = concat((function()
          local _accum_0 = { }
          local _len_0 = 1
          for _index_1 = 1, #coup do
            local c = coup[_index_1]
            _accum_0[_len_0] = c
            _len_0 = _len_0 + 1
          end
          return _accum_0
        end)(), "__")
        do
          local c = coup[self.couleur]
          if c then
            if c:match("(" .. tostring(self._let) .. ".*[-x]" .. tostring(self.position) .. ")") then
              return true
            end
          end
        end
      end
    end,
    deplacer = function(self, pos)
      local x1, y1
      do
        local _obj_0 = self.position
        x1, y1 = _obj_0[1], _obj_0[2]
      end
      local x2, y2
      x2, y2 = pos[1], pos[2]
      self.plateau[y2][x2] = self
      self.plateau[y1][x1] = false
      self.position = pos
    end,
    mouvement = function(self, depart, arrivee)
      return Mouvement(depart, arrivee, self.couleur)
    end,
    __tostring = function(self)
      return tostring(self.sym)
    end
  }
  _base_0.__index = _base_0
  _class_0 = setmetatable({
    __init = function(self, x, y, plateau, couleur)
      self.plateau, self.couleur = plateau, couleur
      self.position = Position({
        x,
        y
      })
      self.sym = char(unicode(self.__class._sym) + 6 * (self.couleur - 1))
      getmetatable(self).__tostring = self.__tostring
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
local Pion
do
  local _class_0
  local _parent_0 = Piece
  local _base_0 = {
    _sym = "♙",
    _let = "P",
    _nom = "Pion",
    autorise = function(self, arrivee, prise)
      if prise == nil then
        prise = false
      end
      local mv = self:mouvement(self.position, arrivee)
      if prise then
        return mv:oblique() and mv[2] == 1
      else
        if mv:droit() then
          return mv[2] == 1 or (self.position[2] == ({
            #plateau - 1,
            2
          })[self.couleur] and mv[2] == 2)
        end
      end
    end,
    deplacer = function(self, pos)
      self.vulnerable_en_passant = select(2, (pos - self.position):abs()) == 2
      return _class_0.__parent.__base.deplacer(self, pos)
    end,
    promouvoir = function(self, p)
      local x, y
      do
        local _obj_0 = self.position
        x, y = _obj_0[1], _obj_0[2]
      end
      self.plateau[y][x] = p(x, y, self.plateau, self.couleur)
    end
  }
  _base_0.__index = _base_0
  setmetatable(_base_0, _parent_0.__base)
  _class_0 = setmetatable({
    __init = function(self, ...)
      return _class_0.__parent.__init(self, ...)
    end,
    __base = _base_0,
    __name = "Pion",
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
  Pion = _class_0
end
local ROI_FINAL_960 = {
  h = 7,
  a = 3
}
local TOUR_FINALE_960 = {
  h = 6,
  a = 4
}
local GLYPHE_960_BLANC = {
  K = "♔",
  Q = "♕",
  R = "♖",
  B = "♗",
  N = "♘"
}
local GLYPHE_960_NOIR = {
  K = "♚",
  Q = "♛",
  R = "♜",
  B = "♝",
  N = "♞"
}
local chaine_960_valide
chaine_960_valide = function(chaine)
  if not (type(chaine) == "string" and #chaine == 8) then
    return false
  end
  local comptes = { }
  for i = 1, 8 do
    local c = chaine:sub(i, i)
    if not (GLYPHE_960_BLANC[c]) then
      return false
    end
    comptes[c] = (comptes[c] or 0) + 1
  end
  return comptes.K == 1 and comptes.Q == 1 and comptes.R == 2 and comptes.B == 2 and comptes.N == 2
end
local lignes_960
lignes_960 = function(chaine)
  local dos_blanc
  do
    local _accum_0 = { }
    local _len_0 = 1
    for i = 1, 8 do
      _accum_0[_len_0] = GLYPHE_960_BLANC[chaine:sub(i, i)]
      _len_0 = _len_0 + 1
    end
    dos_blanc = _accum_0
  end
  local dos_noir
  do
    local _accum_0 = { }
    local _len_0 = 1
    for i = 1, 8 do
      _accum_0[_len_0] = GLYPHE_960_NOIR[chaine:sub(i, i)]
      _len_0 = _len_0 + 1
    end
    dos_noir = _accum_0
  end
  return {
    concat(dos_blanc),
    "♙♙♙♙♙♙♙♙",
    "□□□□□□□□",
    "□□□□□□□□",
    "□□□□□□□□",
    "□□□□□□□□",
    "♟♟♟♟♟♟♟♟",
    concat(dos_noir)
  }
end
local entre_960
entre_960 = function(a, b)
  local pas = a <= b and 1 or -1
  local r = { }
  local x = a
  while true do
    r[#r + 1] = x
    if x == b then
      break
    end
    x = x + pas
  end
  return r
end
local placer_roque_960
placer_roque_960 = function(plateau, roi, tour, pos_roi, pos_tour)
  local kx, ky
  do
    local _obj_0 = roi.position
    kx, ky = _obj_0[1], _obj_0[2]
  end
  local tx, ty
  do
    local _obj_0 = tour.position
    tx, ty = _obj_0[1], _obj_0[2]
  end
  plateau[ky][kx] = false
  plateau[ty][tx] = false
  roi.position = Position(pos_roi)
  plateau[pos_roi[2]][pos_roi[1]] = roi
  tour.position = Position(pos_tour)
  plateau[pos_tour[2]][pos_tour[1]] = tour
  return true
end
local viser_tour_960
viser_tour_960 = function(roi, arrivee)
  local x, y
  do
    local _obj_0 = roi.position
    x, y = _obj_0[1], _obj_0[2]
  end
  local ax, ay
  ax, ay = arrivee[1], arrivee[2]
  if not (ay == y) then
    return nil
  end
  local echiquier = roi.plateau
  local cible = echiquier[ay] and echiquier[ay][ax]
  if cible and cible._let == "T" and cible.couleur == roi.couleur then
    return cible
  end
  if ax == 7 or ax == 3 then
    for tx = 1, 8 do
      local t = echiquier[y][tx]
      if t and t._let == "T" and t.couleur == roi.couleur and (tx > x) == (ax == 7) then
        return t
      end
    end
  end
  return nil
end
local Roi
do
  local _class_0
  local _parent_0 = Piece
  local _base_0 = {
    _sym = "♔",
    _let = "R",
    _nom = "Roi",
    roi = true,
    autorise = function(self, arrivee)
      local x, y
      do
        local _obj_0 = self.position
        x, y = _obj_0[1], _obj_0[2]
      end
      if self.plateau.chess960 then
        do
          local tour = viser_tour_960(self, arrivee)
          if tour then
            return tour
          end
        end
        local mv = self:mouvement(self.position, arrivee)
        if select(2, mv:abs()) == 1 then
          return true
        end
        return false
      end
      local mv = self:mouvement(self.position, arrivee)
      if select(2, mv:abs()) == 1 then
        return true
      elseif mv[2] == 0 and abs(mv[1]) == 2 then
        local tour = self.plateau[y][({
          [-2] = 1,
          [2] = 8
        })[mv[1]]]
        if tour and not (self:bouge() or tour:bouge()) then
          return tour
        end
      end
    end
  }
  _base_0.__index = _base_0
  setmetatable(_base_0, _parent_0.__base)
  _class_0 = setmetatable({
    __init = function(self, ...)
      return _class_0.__parent.__init(self, ...)
    end,
    __base = _base_0,
    __name = "Roi",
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
  Roi = _class_0
end
local Dame
do
  local _class_0
  local _parent_0 = Piece
  local _base_0 = {
    _sym = "♕",
    _let = "D",
    _nom = "Dame",
    autorise = function(self, arrivee)
      local mv = self:mouvement(self.position, arrivee)
      return mv:droit() or mv:oblique()
    end
  }
  _base_0.__index = _base_0
  setmetatable(_base_0, _parent_0.__base)
  _class_0 = setmetatable({
    __init = function(self, ...)
      return _class_0.__parent.__init(self, ...)
    end,
    __base = _base_0,
    __name = "Dame",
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
  Dame = _class_0
end
local Fou
do
  local _class_0
  local _parent_0 = Piece
  local _base_0 = {
    _sym = "♗",
    _let = "F",
    _nom = "Fou",
    autorise = function(self, arrivee)
      local mv = self:mouvement(self.position, arrivee)
      return mv:oblique()
    end
  }
  _base_0.__index = _base_0
  setmetatable(_base_0, _parent_0.__base)
  _class_0 = setmetatable({
    __init = function(self, ...)
      return _class_0.__parent.__init(self, ...)
    end,
    __base = _base_0,
    __name = "Fou",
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
  Fou = _class_0
end
local Tour
do
  local _class_0
  local _parent_0 = Piece
  local _base_0 = {
    _sym = "♖",
    _let = "T",
    _nom = "Tour",
    autorise = function(self, arrivee)
      local mv = self:mouvement(self.position, arrivee)
      return mv:droit()
    end
  }
  _base_0.__index = _base_0
  setmetatable(_base_0, _parent_0.__base)
  _class_0 = setmetatable({
    __init = function(self, ...)
      return _class_0.__parent.__init(self, ...)
    end,
    __base = _base_0,
    __name = "Tour",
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
  Tour = _class_0
end
local Cavalier
do
  local _class_0
  local _parent_0 = Piece
  local _base_0 = {
    _sym = "♘",
    _let = "C",
    _nom = "Cavalier",
    autorise = function(self, arrivee)
      local mv = self:mouvement(self.position, arrivee)
      return mv:abs() == 1 and mv:coef() == .5
    end
  }
  _base_0.__index = _base_0
  setmetatable(_base_0, _parent_0.__base)
  _class_0 = setmetatable({
    __init = function(self, ...)
      return _class_0.__parent.__init(self, ...)
    end,
    __base = _base_0,
    __name = "Cavalier",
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
  Cavalier = _class_0
end
local creer
creer = function(self, couleur)
  return function(x, y, plateau)
    return self(x, y, plateau, couleur)
  end
end
local pieces
do
  local _tbl_0 = { }
  for i, _des_0 in ipairs({
    {
      Roi,
      blanc
    },
    {
      Dame,
      blanche
    },
    {
      Tour,
      blanche
    },
    {
      Fou,
      blanc
    },
    {
      Cavalier,
      blanc
    },
    {
      Pion,
      blanc
    },
    {
      Roi,
      noir
    },
    {
      Dame,
      noire
    },
    {
      Tour,
      noire
    },
    {
      Fou,
      noir
    },
    {
      Cavalier,
      noir
    },
    {
      Pion,
      noir
    }
  }) do
    local p, couleur
    p, couleur = _des_0[1], _des_0[2]
    _tbl_0[char(9811 + i)] = creer(p, couleur)
  end
  pieces = _tbl_0
end
pieces["□"] = function()
  return false
end
pieces[" "] = function()
  return false
end
local passage_valide
passage_valide = function(cible, piece, depart, arrivee)
  if not (cible and piece and piece._let == "P") then
    return false
  end
  if not (cible ~= piece and cible.position and depart and arrivee) then
    return false
  end
  local xc, yc
  do
    local _obj_0 = cible.position
    xc, yc = _obj_0[1], _obj_0[2]
  end
  local xd, yd
  xd, yd = depart[1], depart[2]
  local xa, ya
  xa, ya = arrivee[1], arrivee[2]
  if not (xc == xa and yc == yd and abs(xd - xc) == 1) then
    return false
  end
  return Mouvement(cible.position, arrivee, piece.couleur)[2] == 1
end
local lire_charge
lire_charge = function(jeu, f)
  local joueur = tonumber(f:read())
  local restants = (f:read() or ""):match("^coups=(.*)$")
  local ligne_histo = f:read()
  local data = f:read("*a"):gsub("\n+$", "")
  if not (joueur and restants and ligne_histo) then
    return false
  end
  local lignes
  do
    local _accum_0 = { }
    local _len_0 = 1
    for l in data:gmatch("[^\n]+") do
      _accum_0[_len_0] = l
      _len_0 = _len_0 + 1
    end
    lignes = _accum_0
  end
  if not (#lignes == #plateau) then
    return false
  end
  jeu.joueur = joueur
  do
    local _accum_0 = { }
    local _len_0 = 1
    for c in restants:gmatch("%S+") do
      _accum_0[_len_0] = c
      _len_0 = _len_0 + 1
    end
    jeu.coups_uci = _accum_0
  end
  do
    local _accum_0 = { }
    local _len_0 = 1
    for coup in ligne_histo:gmatch("[^,]+") do
      do
        local _accum_1 = { }
        local _len_1 = 1
        for c in coup:gmatch("%S+") do
          _accum_1[_len_1] = c
          _len_1 = _len_1 + 1
        end
        _accum_0[_len_0] = _accum_1
      end
      _len_0 = _len_0 + 1
    end
    jeu.historique = _accum_0
  end
  jeu:creer_plateau(lignes)
  return true
end
do
  local _with_0 = {
    pieces = pieces,
    Roi = Roi,
    Dame = Dame,
    Tour = Tour,
    Fou = Fou,
    Cavalier = Cavalier,
    Pion = Pion
  }
  local joueurs = {
    noir,
    blanc
  }
  _with_0.sans_verification = false
  _with_0.autre_joueur = function(self)
    return joueurs[self.joueur % 2 + 1]
  end
  _with_0.afficher = function(self)
    return concat((function()
      local _accum_0 = { }
      local _len_0 = 1
      for _, ligne in rpairs(self.plateau) do
        _accum_0[_len_0] = concat((function()
          local _accum_1 = { }
          local _len_1 = 1
          for _index_0 = 1, #ligne do
            local x = ligne[_index_0]
            _accum_1[_len_1] = tostring(x or ' ')
            _len_1 = _len_1 + 1
          end
          return _accum_1
        end)())
        _len_0 = _len_0 + 1
      end
      return _accum_0
    end)(), "\n")
  end
  _with_0.charger = function(self)
    self.chess960 = false
    self.chaine_960 = nil
    self.droits_roque = nil
    self.origines_tours = nil
    self.plateau = nil
    do
      local f = open(SAV)
      if f then
        local valide = pcall(lire_charge, self, f)
        f:close()
        if not (valide) then
          self.plateau = nil
        end
      end
    end
    if not self.plateau then
      return self:commencer()
    end
  end
  _with_0.sauver = function(self)
    do
      local f = open(SAV, "w")
      if f then
        f:write(tostring(self.joueur) .. "\n")
        f:write("coups=" .. tostring(concat(self.coups_uci or { }, ' ')) .. "\n")
        f:write(concat((function()
          local _accum_0 = { }
          local _len_0 = 1
          local _list_0 = self.historique
          for _index_0 = 1, #_list_0 do
            local h = _list_0[_index_0]
            _accum_0[_len_0] = concat(h, ' ')
            _len_0 = _len_0 + 1
          end
          return _accum_0
        end)(), ',') .. "\n")
        f:write(self:afficher())
        return f:close()
      end
    end
  end
  _with_0.pieces = function(self)
    local _accum_0 = { }
    local _len_0 = 1
    local _list_0 = self.plateau
    for _index_0 = 1, #_list_0 do
      local l = _list_0[_index_0]
      for _index_1 = 1, #l do
        local p = l[_index_1]
        if p then
          _accum_0[_len_0] = p
          _len_0 = _len_0 + 1
        end
      end
    end
    return _accum_0
  end
  _with_0.creer_plateau = function(self, lignes)
    self.plateau = { }
    for y, l in rpairs(lignes) do
      do
        local _accum_0 = { }
        local _len_0 = 1
        for x = 1, len(l) do
          _accum_0[_len_0] = pieces[sub(l, x, x)](x, y, self.plateau)
          _len_0 = _len_0 + 1
        end
        self.plateau[y] = _accum_0
      end
    end
    self.plateau.pieces = pieces
    self.plateau.historique = self.historique
    self.plateau.chess960 = self.chess960
    self.roi = { }
    local _list_0 = self:pieces()
    for _index_0 = 1, #_list_0 do
      local p = _list_0[_index_0]
      if p.roi then
        self.roi[p.couleur] = p
      end
    end
  end
  _with_0.commencer = function(self, chaine)
    if chaine ~= nil then
      return self:disposer_960(chaine)
    end
    self.chess960 = false
    self.chaine_960 = nil
    self.origines_tours = nil
    self.droits_roque = nil
    self.joueur = blanc
    self.historique = { }
    self.coups_uci = { }
    self.piece = nil
    self.message = ""
    self.clics_piece = 0
    return self:creer_plateau((function()
      local _accum_0 = { }
      local _len_0 = 1
      for _, l in rpairs(plateau) do
        _accum_0[_len_0] = l
        _len_0 = _len_0 + 1
      end
      return _accum_0
    end)())
  end
  _with_0.choisir = function(self, pos)
    local x1, y1
    x1, y1 = pos[1], pos[2]
    if not (self.plateau) then
      return 
    end
    if not (self.plateau[y1]) then
      return 
    end
    if not (x1 >= 1 and x1 <= #self.plateau[y1]) then
      return 
    end
    local piece = self.plateau[y1][x1]
    if self.piece and piece == self.piece and self.depart == pos then
      self.clics_piece = self.clics_piece + 1
      if self.clics_piece >= 2 then
        self.message = tostring(piece._nom) .. " désélectionné" .. tostring(piece._nom == 'Dame' and 'e' or '')
        self.piece = nil
        self.clics_piece = 0
        return nil
      else
        self.message = tostring(piece._nom) .. " toujours sélectionné" .. tostring(piece._nom == 'Dame' and 'e' or '') .. " (cliquer encore une fois pour désélectionner)"
        return self.piece
      end
    end
    self.depart = pos
    self.clics_piece = 0
    self.message = ""
    if not piece then
      self.message = "Case vide"
      return nil
    end
    if piece.couleur ~= self.joueur then
      local couleur_adverse = piece.couleur == blanc and "blanche" or "noire"
      local joueur_actuel = self.joueur == blanc and "blancs" or "noirs"
      self.message = "C'est aux " .. tostring(joueur_actuel) .. " de jouer (pièce " .. tostring(couleur_adverse) .. " sélectionnée)"
      return nil
    end
    if piece and piece.couleur == self.joueur then
      self.piece = piece
      for x2 = 1, #self.plateau[1] do
        for y2 = 1, #self.plateau do
          local but = Position({
            x2,
            y2
          })
          if self:verifier_coup(but, nil, false, false, self.sans_verification) then
            self.message = tostring(piece._nom) .. " sélectionné" .. tostring(piece._nom == 'Dame' and 'e' or '') .. " en " .. tostring(self.depart)
            return piece
          end
        end
      end
      if self.sans_verification then
        self.message = tostring(piece._nom) .. " sélectionné" .. tostring(piece._nom == 'Dame' and 'e' or '') .. " en " .. tostring(self.depart) .. " (vérifications désactivées)"
        return piece
      end
      self.piece = nil
      local en_echec = self:case_menacee(self.roi[self.joueur].position, (self.joueur == blanc) and noir or blanc)
      if en_echec then
        self.message = tostring(piece._nom) .. " : aucun coup possible, le roi est en échec"
      else
        self.message = tostring(piece._nom) .. " : aucun coup possible"
      end
      return nil
    end
  end
  _with_0.deplacer = function(self, pos)
    local valide, prise, roque = self:verifier_coup(pos, self.piece, true, false, self.sans_verification)
    if not valide then
      self.message = "Coup illégal (" .. tostring(self.piece._nom) .. " reste sélectionné" .. tostring(self.piece._nom == 'Dame' and 'e' or '') .. ")"
      return nil
    end
    if valide then
      local x, y
      x, y = pos[1], pos[2]
      local roi_avant = nil
      local tour_avant = nil
      local cible_notation = pos
      if self.chess960 and roque then
        roi_avant = self.piece.position
        tour_avant = roque.position
        local cote = tour_avant[1] > roi_avant[1] and "h" or "a"
        local cible_roi = Position({
          ROI_FINAL_960[cote],
          y
        })
        local cible_tour = Position({
          TOUR_FINALE_960[cote],
          y
        })
        cible_notation = tour_avant
        placer_roque_960(self.plateau, self.piece, roque, cible_roi, cible_tour)
      else
        self.piece:deplacer(pos)
        if roque then
          roque.position_initiale = roque.position
          roque:deplacer(Position({
            (x + self.depart[1]) / 2,
            y
          }))
        end
      end
      local roi_menace, cause = self:case_menacee(self.roi[self.joueur].position)
      if roi_menace and not self.sans_verification then
        self.message = "Il faut sortir de l'échec : " .. cause
        if self.chess960 and roque then
          placer_roque_960(self.plateau, self.piece, roque, roi_avant, tour_avant)
        else
          self.piece:deplacer(self.depart)
          self.plateau[y][x] = prise or false
          if roque then
            roque:deplacer(roque.position_initiale)
          end
        end
        self.piece = nil
        self.clics_piece = 0
        return 
      end
      if prise and self.prise_en_passant and passage_valide(self.prise_en_passant, self.piece, self.depart, pos) then
        local xp, yp
        do
          local _obj_0 = self.prise_en_passant.position
          xp, yp = _obj_0[1], _obj_0[2]
        end
        self.plateau[yp][xp] = false
        self.prise_en_passant = nil
      end
      self.prise_en_passant = nil
      if self.piece._let == "P" then
        if (y == 1 or y == #self.plateau) then
          self.a_promouvoir = self.piece
        end
        if self.piece.vulnerable_en_passant then
          self.prise_en_passant = self.piece
        end
      end
      if self.chess960 then
        self:maj_droits_960(prise)
      end
      local coup = tostring(self.piece._let) .. tostring(self.depart) .. tostring(prise and 'x' or '-') .. tostring(cible_notation)
      local prochain_joueur = (self.joueur == blanc) and "noirs" or "blancs"
      self.message = tostring(coup) .. " — Au tour des " .. tostring(prochain_joueur)
      self.clics_piece = 0
      if self.joueur == blanc then
        self.historique[#self.historique + 1] = {
          coup
        }
        self.joueur = noir
      else
        insert(self.historique[#self.historique], coup)
        self.joueur = blanc
      end
      self.piece = nil
      return pos
    end
  end
  _with_0.toucher = function(self, pos)
    pos = Position(pos)
    if self.piece then
      local x, y
      x, y = pos[1], pos[2]
      if not (self.plateau) then
        return 
      end
      if not (self.plateau[y]) then
        return 
      end
      if not (x >= 1 and x <= #self.plateau[y]) then
        return 
      end
      local piece_cliquee = self.plateau[y][x]
      if piece_cliquee == self.piece and self.depart == pos then
        return self:choisir(pos)
      else
        return self:deplacer(pos)
      end
    else
      return self:choisir(pos)
    end
  end
  _with_0.chemin_libre = function(self, depart, arrivee)
    local x1, y1
    x1, y1 = depart[1], depart[2]
    local dx, dy
    do
      local _obj_0 = Mouvement(depart, arrivee)
      dx, dy = _obj_0[1], _obj_0[2]
    end
    local n = max(abs(dx), abs(dy))
    dx, dy = dx / n, dy / n
    for i = 1, n - 1 do
      if self.plateau[y1 + i * dy] and self.plateau[y1 + i * dy][x1 + i * dx] then
        return false
      end
    end
    return true
  end
  _with_0.verifier_coup = function(self, arrivee, piece, roque, check_attack, ignorer_passage)
    if piece == nil then
      piece = self.piece
    end
    if roque == nil then
      roque = false
    end
    if check_attack == nil then
      check_attack = false
    end
    if ignorer_passage == nil then
      ignorer_passage = false
    end
    local x2, y2
    x2, y2 = arrivee[1], arrivee[2]
    local prise = self.plateau[y2][x2] or (not ignorer_passage and passage_valide(self.prise_en_passant, piece, piece.position, arrivee) and self.prise_en_passant)
    if self.chess960 and piece and piece.roi and prise and prise._let == "T" and prise.couleur == piece.couleur and y2 == piece.position[2] then
      prise = false
    end
    if prise and prise.couleur == piece.couleur then
      return nil, "Couleur identique : " .. tostring(piece.couleur) .. ", " .. tostring(prise.couleur)
    end
    local legal = piece:autorise(arrivee, prise or check_attack)
    if self.chess960 and roque and piece and piece.roi and type(legal) == "table" and legal._let == "T" then
      if self:roque_960_valide(piece, legal, arrivee) then
        return true, false, legal
      end
      local tx, ty
      do
        local _obj_0 = legal.position
        tx, ty = _obj_0[1], _obj_0[2]
      end
      if not (x2 == tx and y2 == ty) then
        local mv = Mouvement(piece.position, arrivee)
        if select(2, mv:abs()) == 1 and self:chemin_libre(piece.position, arrivee) then
          return true, prise, false
        end
      end
      return false
    end
    if roque and type(legal) == "table" and legal._let == "T" then
      if self:case_menacee(piece.position) then
        legal = false
      else
        local d = piece.position[1]
        local delta = (x2 - d) / abs(x2 - d)
        for x = d + delta, x2 - delta, delta do
          if self:case_menacee(Position({
            x,
            y2
          })) then
            legal = false
            break
          end
        end
      end
    end
    if legal and self:chemin_libre(piece.position, arrivee) then
      return true, prise, type(legal) == "table" and legal
    end
    return false
  end
  _with_0.case_menacee = function(self, case)
    local x, y
    x, y = case[1], case[2]
    local menacee = self.plateau[y][x]
    local target_color = menacee and menacee.couleur or self.joueur
    local _list_0 = self:pieces()
    for _index_0 = 1, #_list_0 do
      local _continue_0 = false
      repeat
        local piece = _list_0[_index_0]
        if piece.position == case then
          _continue_0 = true
          break
        end
        if piece.couleur ~= target_color and self:verifier_coup(case, piece, false, true) then
          if menacee then
            return true, tostring(menacee) .. " " .. tostring(menacee.position) .. " menacée par " .. tostring(piece) .. " " .. tostring(piece.position)
          else
            return true, "case " .. tostring(case) .. " menacée par " .. tostring(piece) .. " " .. tostring(piece.position)
          end
        end
        _continue_0 = true
      until true
      if not _continue_0 then
        break
      end
    end
  end
  _with_0.disposer_960 = function(self, chaine)
    if not (chaine_960_valide(chaine)) then
      return nil, "chaîne 960 invalide : " .. tostring(tostring(chaine))
    end
    self.chess960 = true
    self.chaine_960 = chaine
    self.joueur = blanc
    self.historique = { }
    self.coups_uci = { }
    self.piece = nil
    self.depart = nil
    self.message = ""
    self.clics_piece = 0
    self.prise_en_passant = nil
    self.a_promouvoir = nil
    self.origines_tours = {
      [blanc] = { },
      [noir] = { }
    }
    self.droits_roque = {
      [blanc] = { },
      [noir] = { }
    }
    self:creer_plateau(lignes_960(chaine))
    local _list_0 = {
      blanc,
      noir
    }
    for _index_0 = 1, #_list_0 do
      local couleur = _list_0[_index_0]
      local dos = couleur == blanc and 8 or 1
      for x = 1, 8 do
        local p = self.plateau[dos][x]
        if p and p._let == "T" then
          self.origines_tours[couleur][#self.origines_tours[couleur] + 1] = x
          self.droits_roque[couleur][x] = true
        end
      end
    end
    return true
  end
  _with_0.droits_960 = function(self, couleur)
    couleur = couleur or self.joueur
    local droits = self.droits_roque and self.droits_roque[couleur]
    local _tbl_0 = { }
    for col, _ in pairs(droits or { }) do
      _tbl_0[col] = true
    end
    return _tbl_0
  end
  _with_0.maj_droits_960 = function(self, prise)
    if not (self.chess960 and self.droits_roque) then
      return 
    end
    if self.piece and self.piece.roi then
      self.droits_roque[self.piece.couleur] = { }
    elseif self.piece and self.piece._let == "T" and self.depart then
      local dos = self.piece.couleur == blanc and 8 or 1
      if self.depart[2] == dos then
        self.droits_roque[self.piece.couleur][self.depart[1]] = nil
      end
    end
    if prise and prise._let == "T" and prise.position then
      local dos = prise.couleur == blanc and 8 or 1
      if prise.position[2] == dos then
        local dr = self.droits_roque[prise.couleur]
        if dr then
          dr[prise.position[1]] = nil
        end
      end
    end
    return true
  end
  _with_0.roque_960_valide = function(self, roi, tour, arrivee)
    if not (roi and tour and arrivee) then
      return false
    end
    if not (tour._let == "T" and tour.couleur == roi.couleur) then
      return false
    end
    local kx, ky
    do
      local _obj_0 = roi.position
      kx, ky = _obj_0[1], _obj_0[2]
    end
    local tx, ty
    do
      local _obj_0 = tour.position
      tx, ty = _obj_0[1], _obj_0[2]
    end
    local ax, ay
    ax, ay = arrivee[1], arrivee[2]
    local dos = roi.couleur == blanc and 8 or 1
    if not (ky == dos and ty == dos and ay == dos) then
      return false
    end
    local cote = tx > kx and "h" or (tx < kx and "a" or nil)
    if not (cote) then
      return false
    end
    local dest_roi = ROI_FINAL_960[cote]
    local dest_tour = TOUR_FINALE_960[cote]
    if not ((ax == tx and ay == ty) or (ax == dest_roi and ay == dos)) then
      return false
    end
    local droits = self.droits_roque and self.droits_roque[roi.couleur]
    if not (droits and droits[tx]) then
      return false
    end
    local _list_0 = entre_960(kx, dest_roi)
    for _index_0 = 1, #_list_0 do
      local x = _list_0[_index_0]
      local p = self.plateau[dos][x]
      if p and p ~= roi and p ~= tour then
        return false
      end
    end
    local _list_1 = entre_960(tx, dest_tour)
    for _index_0 = 1, #_list_1 do
      local x = _list_1[_index_0]
      local p = self.plateau[dos][x]
      if p and p ~= roi and p ~= tour then
        return false
      end
    end
    local _list_2 = entre_960(kx, dest_roi)
    for _index_0 = 1, #_list_2 do
      local x = _list_2[_index_0]
      if self:case_menacee(Position({
        x,
        dos
      })) then
        return false
      end
    end
    return true
  end
  _with_0.generer_position_960 = function(self, n)
    local rangs = {
      nil,
      nil,
      nil,
      nil,
      nil,
      nil,
      nil,
      nil
    }
    local lb = n % 4
    n = math.floor(n / 4)
    rangs[lb * 2 + 2] = "B"
    local db = n % 4
    n = math.floor(n / 4)
    rangs[db * 2 + 1] = "B"
    local empties
    do
      local _accum_0 = { }
      local _len_0 = 1
      for i = 1, 8 do
        if rangs[i] == nil then
          _accum_0[_len_0] = i
          _len_0 = _len_0 + 1
        end
      end
      empties = _accum_0
    end
    local q = n % 6
    n = math.floor(n / 6)
    rangs[empties[q + 1]] = "Q"
    do
      local _accum_0 = { }
      local _len_0 = 1
      for i = 1, 8 do
        if rangs[i] == nil then
          _accum_0[_len_0] = i
          _len_0 = _len_0 + 1
        end
      end
      empties = _accum_0
    end
    local combos = { }
    for a = 1, #empties do
      for b = a + 1, #empties do
        combos[#combos + 1] = {
          a,
          b
        }
      end
    end
    local k = n % 10
    n = math.floor(n / 10)
    local a, b = combos[k + 1][1], combos[k + 1][2]
    rangs[empties[a]] = "N"
    rangs[empties[b]] = "N"
    do
      local _accum_0 = { }
      local _len_0 = 1
      for i = 1, 8 do
        if rangs[i] == nil then
          _accum_0[_len_0] = i
          _len_0 = _len_0 + 1
        end
      end
      empties = _accum_0
    end
    rangs[empties[1]] = "R"
    rangs[empties[2]] = "K"
    rangs[empties[3]] = "R"
    return concat(rangs)
  end
  _with_0.tirer_position_960 = function(self)
    return self:generer_position_960(math.random(0, 959))
  end
  return _with_0
end
