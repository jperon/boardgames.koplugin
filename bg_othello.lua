local open
open = io.open
local concat
concat = table.concat
local DataStorage = require("datastorage")
local Notation = require("bg_notation")
local SAV = tostring(DataStorage:getDataDir()) .. "/othello.sav"
do
  local _with_0 = { }
  local joueurs = {
    2,
    1
  }
  _with_0.afficher = function(self)
    return concat((function()
      local _accum_0 = { }
      local _len_0 = 1
      local _list_0 = self.plateau
      for _index_0 = 1, #_list_0 do
        local ligne = _list_0[_index_0]
        _accum_0[_len_0] = concat(ligne)
        _len_0 = _len_0 + 1
      end
      return _accum_0
    end)(), "\n")
  end
  _with_0.coups = function(self)
    local _accum_0 = { }
    local _len_0 = 1
    local _list_0 = self.journal
    for _index_0 = 1, #_list_0 do
      local nom = _list_0[_index_0]
      _accum_0[_len_0] = nom
      _len_0 = _len_0 + 1
    end
    return _accum_0
  end
  _with_0.texte_journal = function(self)
    local _texte = { }
    for i, nom in ipairs(self.journal) do
      _texte[#_texte + 1] = tostring(nom) .. ":" .. tostring(self.camps[i])
    end
    return Notation.joindre(_texte)
  end
  _with_0.lire_journal = function(self, texte)
    self.journal, self.camps = { }, { }
    local _list_0 = Notation.separer(texte)
    for _index_0 = 1, #_list_0 do
      local entree = _list_0[_index_0]
      local nom, camp = entree:match("^([%a%d]+):(%d)$")
      if nom and (camp == '1' or camp == '2') then
        self.journal[#self.journal + 1] = nom
        self.camps[#self.camps + 1] = tonumber(camp)
      end
    end
  end
  _with_0.charger = function(self)
    self.plateau = nil
    do
      local f = open(SAV)
      if f then
        self.joueur = tonumber(f:read())
        self:lire_journal(f:read("*l"))
        local data = f:read("*a")
        f:close()
        do
          local _accum_0 = { }
          local _len_0 = 1
          for ligne in data:gmatch("[^\n]+") do
            do
              local _accum_1 = { }
              local _len_1 = 1
              for i = 1, #ligne do
                _accum_1[_len_1] = tonumber(ligne:sub(i, i))
                _len_1 = _len_1 + 1
              end
              _accum_0[_len_0] = _accum_1
            end
            _len_0 = _len_0 + 1
          end
          self.plateau = _accum_0
        end
      end
    end
    if not self.plateau or #self.plateau ~= 8 then
      return self:commencer()
    end
  end
  _with_0.commencer = function(self)
    self.journal, self.camps = { }, { }
    self.plateau = {
      {
        0,
        0,
        0,
        0,
        0,
        0,
        0,
        0
      },
      {
        0,
        0,
        0,
        0,
        0,
        0,
        0,
        0
      },
      {
        0,
        0,
        0,
        0,
        0,
        0,
        0,
        0
      },
      {
        0,
        0,
        0,
        1,
        2,
        0,
        0,
        0
      },
      {
        0,
        0,
        0,
        2,
        1,
        0,
        0,
        0
      },
      {
        0,
        0,
        0,
        0,
        0,
        0,
        0,
        0
      },
      {
        0,
        0,
        0,
        0,
        0,
        0,
        0,
        0
      },
      {
        0,
        0,
        0,
        0,
        0,
        0,
        0,
        0
      }
    }
    self.joueur = 2
  end
  _with_0.coup_possible = function(self)
    local fini = true
    for y = 1, #self.plateau do
      for x = 1, #self.plateau[y] do
        if self:verifier_coup(x, y) then
          return true
        end
        if fini and self.plateau[y][x] == 0 then
          fini = false
        end
      end
    end
    return false, fini or self:scores()[self.joueur] == 0
  end
  _with_0.passer = function(self)
    if not self:coup_possible() then
      self.joueur = joueurs[self.joueur]
      return self.joueur
    end
  end
  _with_0.placer = function(self, x, y)
    local plateau, autre_joueur = self.plateau, joueurs[self.joueur]
    do
      local rangees = self:verifier_coup(x, y)
      if rangees then
        plateau[y][x] = self.joueur
        for _index_0 = 1, #rangees do
          local rangee = rangees[_index_0]
          for _index_1 = 1, #rangee do
            local _des_0 = rangee[_index_1]
            local _x, _y
            _x, _y = _des_0[1], _des_0[2]
            plateau[_y][_x] = self.joueur
          end
        end
        self.journal[#self.journal + 1] = Notation.nom(x, y, 8, true)
        self.camps[#self.camps + 1] = self.joueur
        self.joueur = autre_joueur
      end
    end
    return self.joueur
  end
  _with_0.sauver = function(self)
    do
      local f = open(SAV, "w")
      if f then
        f:write(tostring(self.joueur) .. "\n")
        f:write(tostring(self:texte_journal()) .. "\n")
        f:write(self:afficher())
        return f:close()
      end
    end
  end
  _with_0.scores = function(self)
    local _scores = {
      0,
      0
    }
    local _list_0 = self.plateau
    for _index_0 = 1, #_list_0 do
      local ligne = _list_0[_index_0]
      for _index_1 = 1, #ligne do
        local cellule = ligne[_index_1]
        if cellule ~= 0 then
          local _update_0 = cellule
          _scores[_update_0] = _scores[_update_0] + 1
        end
      end
    end
    return _scores
  end
  _with_0.verifier_coup = function(self, x, y)
    local plateau, autre_joueur = self.plateau, joueurs[self.joueur]
    if plateau[y][x] == 0 then
      local rangees = { }
      for dx = -1, 1 do
        for dy = -1, 1 do
          local _continue_0 = false
          repeat
            local _x = x + dx
            local _y = y + dy
            if (dx == 0 and dy == 0) or _y < 1 or _y > 8 then
              _continue_0 = true
              break
            end
            if _x < 1 or _x > 8 then
              break
            end
            local rangee = { }
            while plateau[_y][_x] == autre_joueur do
              rangee[#rangee + 1] = {
                _x,
                _y
              }
              _x = _x + dx
              _y = _y + dy
              if _x < 1 or _x > 8 or _y < 1 or _y > 8 then
                break
              end
            end
            if _x > 0 and _y > 0 and _x < 9 and _y < 9 and #rangee > 0 and plateau[_y][_x] == self.joueur then
              rangees[#rangees + 1] = rangee
            end
            _continue_0 = true
          until true
          if not _continue_0 then
            break
          end
        end
      end
      return #rangees > 0 and rangees
    end
  end
  return _with_0
end
