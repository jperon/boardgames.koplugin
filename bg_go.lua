local open
open = io.open
local char, byte
do
  local _obj_0 = string
  char, byte = _obj_0.char, _obj_0.byte
end
local concat, remove
do
  local _obj_0 = table
  concat, remove = _obj_0.concat, _obj_0.remove
end
local DataStorage = require("datastorage")
local SAV = tostring(DataStorage:getDataDir()) .. "/go.sav"
local decouper
decouper = function(texte)
  local lignes = { }
  local reste = texte or ""
  while reste and #reste > 0 do
    local pos = reste:find("\n")
    if pos then
      lignes[#lignes + 1] = reste:sub(1, pos - 1)
      reste = reste:sub(pos + 1)
    else
      lignes[#lignes + 1] = reste
      reste = ""
    end
  end
  return lignes
end
do
  local _with_0 = { }
  _with_0.lettre = function(self, x)
    return char(96 + (x > 8 and x + 1 or x))
  end
  _with_0.case = function(self, nom)
    local lettre, chiffres = (nom or ""):match("^(%l)(%d+)$")
    if not (lettre) then
      return nil
    end
    local index = (byte(lettre)) - 96
    local x = index > 9 and index - 1 or index
    if index == 9 or x < 1 or x > self.taille then
      return nil
    end
    local rang = tonumber(chiffres)
    if rang < 1 or rang > self.taille then
      return nil
    end
    return x, self.taille + 1 - rang
  end
  _with_0.nom_case = function(self, x, y)
    return tostring(self:lettre(x)) .. tostring(self.taille + 1 - y)
  end
  _with_0.dans_plateau = function(self, x, y)
    return x >= 1 and x <= self.taille and y >= 1 and y <= self.taille
  end
  _with_0.copier = function(self)
    local copie = { }
    for y = 1, self.taille do
      local ligne = { }
      for x = 1, self.taille do
        ligne[x] = self.plateau[y][x]
      end
      copie[y] = ligne
    end
    return copie
  end
  _with_0.cle = function(self, plateau)
    plateau = plateau or self.plateau
    return concat((function()
      local _accum_0 = { }
      local _len_0 = 1
      for _index_0 = 1, #plateau do
        local ligne = plateau[_index_0]
        _accum_0[_len_0] = concat(ligne)
        _len_0 = _len_0 + 1
      end
      return _accum_0
    end)(), "/")
  end
  _with_0.groupe = function(self, x, y)
    local couleur = self.plateau[y][x]
    if couleur == 0 then
      return { }, { }
    end
    local cases, liberties = { }, { }
    local vus, marques = { }, { }
    vus[y] = { }
    vus[y][x] = true
    local pile = {
      {
        x,
        y
      }
    }
    while #pile > 0 do
      local sommet = remove(pile)
      local cx, cy = sommet[1], sommet[2]
      cases[#cases + 1] = {
        cx,
        cy
      }
      for nx = cx - 1, cx + 1 do
        for ny = cy - 1, cy + 1 do
          local _continue_0 = false
          repeat
            if not ((nx == cx and ny ~= cy) or (nx ~= cx and ny == cy)) then
              _continue_0 = true
              break
            end
            if not (self:dans_plateau(nx, ny)) then
              _continue_0 = true
              break
            end
            local couleur_voisine = self.plateau[ny][nx]
            if couleur_voisine == 0 then
              if not (marques[ny]) then
                marques[ny] = { }
              end
              if not (marques[ny][nx]) then
                marques[ny][nx] = true
                liberties[#liberties + 1] = {
                  nx,
                  ny
                }
              end
            else
              if couleur_voisine == couleur and not (vus[ny] and vus[ny][nx]) then
                if not (vus[ny]) then
                  vus[ny] = { }
                end
                vus[ny][nx] = true
                pile[#pile + 1] = {
                  nx,
                  ny
                }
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
    return cases, liberties
  end
  _with_0.retirer = function(self, x, y, retires)
    local n, adverse = 0, 3 - self.joueur
    for nx = x - 1, x + 1 do
      for ny = y - 1, y + 1 do
        local _continue_0 = false
        repeat
          if not ((nx == x and ny ~= y) or (nx ~= x and ny == y)) then
            _continue_0 = true
            break
          end
          if not (self:dans_plateau(nx, ny)) then
            _continue_0 = true
            break
          end
          if not (self.plateau[ny][nx] == adverse) then
            _continue_0 = true
            break
          end
          local cases, liberties = self:groupe(nx, ny)
          if #liberties == 0 then
            for _index_0 = 1, #cases do
              local _des_0 = cases[_index_0]
              local cx, cy
              cx, cy = _des_0[1], _des_0[2]
              self.plateau[cy][cx] = 0
              if retires then
                retires[#retires + 1] = {
                  cx,
                  cy
                }
              end
            end
            n = n + #cases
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
  _with_0.commencer = function(self, taille, komi)
    taille = taille or 9
    self.taille = taille
    self.komi = komi
    self.plateau = { }
    for _ = 1, taille do
      local ligne = { }
      for _ = 1, taille do
        ligne[#ligne + 1] = 0
      end
      self.plateau[#self.plateau + 1] = ligne
    end
    self.joueur = 1
    self.captures = {
      0,
      0
    }
    self.journal, self.camps = { }, { }
    self.passes = 0
    self.vues = { }
    self.vues[self:cle()] = true
    return self
  end
  _with_0.verifier_coup = function(self, x, y)
    if not (self:dans_plateau(x, y)) then
      return nil, "hors plateau"
    end
    if self.plateau[y][x] ~= 0 then
      return nil, "occupée"
    end
    local plateau = self.plateau
    plateau[y][x] = self.joueur
    local retires = { }
    self:retirer(x, y, retires)
    local _, liberties = self:groupe(x, y)
    local deja_vue = false
    if #liberties > 0 then
      deja_vue = self.vues[self:cle()]
    end
    for _index_0 = 1, #retires do
      local _des_0 = retires[_index_0]
      local cx, cy
      cx, cy = _des_0[1], _des_0[2]
      plateau[cy][cx] = 3 - self.joueur
    end
    plateau[y][x] = 0
    if #liberties == 0 then
      return nil, "suicide"
    end
    if deja_vue then
      return nil, "ko"
    end
    return true
  end
  _with_0.placer = function(self, x, y)
    if not (self:dans_plateau(x, y)) then
      return nil
    end
    if not (self:verifier_coup(x, y)) then
      return nil
    end
    self.plateau[y][x] = self.joueur
    local _update_0 = self.joueur
    self.captures[_update_0] = self.captures[_update_0] + self:retirer(x, y)
    self.journal[#self.journal + 1] = self:nom_case(x, y)
    self.camps[#self.camps + 1] = self.joueur
    self.vues[self:cle()] = true
    self.passes = 0
    self.joueur = 3 - self.joueur
    return self
  end
  _with_0.passer = function(self)
    self.journal[#self.journal + 1] = "pass"
    self.camps[#self.camps + 1] = self.joueur
    self.passes = self.passes + 1
    self.joueur = 3 - self.joueur
    return self
  end
  _with_0.deux_passes = function(self)
    local n = #self.journal
    return n >= 2 and self.journal[n] == "pass" and self.journal[n - 1] == "pass"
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
  _with_0.rejouer = function(self, liste)
    self:commencer(self.taille)
    for i, nom in ipairs(liste or { }) do
      if nom == "pass" then
        self:passer()
      else
        local x, y = self:case(nom)
        if not (x) then
          return nil, "coup illégal n°" .. tostring(i) .. " : " .. tostring(nom)
        end
        if not (self:verifier_coup(x, y)) then
          return nil, "coup illégal n°" .. tostring(i) .. " : " .. tostring(nom)
        end
        self:placer(x, y)
      end
    end
    return true
  end
  _with_0.exporter = function(self)
    local entete = tostring(self.taille) .. "\n" .. tostring(self.joueur) .. "\n" .. tostring(self.captures[1]) .. " " .. tostring(self.captures[2]) .. "\n"
    local buf = {
      entete .. concat(self.journal, ",")
    }
    local _list_0 = self.plateau
    for _index_0 = 1, #_list_0 do
      local ligne = _list_0[_index_0]
      buf[#buf + 1] = concat((function()
        local _accum_0 = { }
        local _len_0 = 1
        for _index_1 = 1, #ligne do
          local c = ligne[_index_1]
          _accum_0[_len_0] = tostring(c)
          _len_0 = _len_0 + 1
        end
        return _accum_0
      end)())
    end
    if self.komi ~= nil then
      buf[#buf + 1] = "komi " .. tostring(self.komi)
    end
    return concat(buf, "\n")
  end
  _with_0.importer = function(self, texte)
    local lignes = decouper(texte)
    if #lignes < 5 then
      return false
    end
    local taille_lue = tonumber(lignes[1])
    if not (taille_lue == 9 or taille_lue == 13 or taille_lue == 19) then
      return false
    end
    local joueur_lu = tonumber(lignes[2])
    if not (joueur_lu == 1 or joueur_lu == 2) then
      return false
    end
    local nb1, nb2 = lignes[3]:match("^(%d+)%s+(%d+)$")
    if not (nb1 and nb2) then
      return false
    end
    if not (#lignes == taille_lue + 4 or #lignes == taille_lue + 5) then
      return false
    end
    local komi_lu = nil
    if #lignes == taille_lue + 5 then
      local mot, valeur = lignes[#lignes]:match("^%s*(%a+)%s+(.-)%s*$")
      if not (mot == "komi") then
        return false
      end
      komi_lu = tonumber(valeur)
      if not (komi_lu) then
        return false
      end
    end
    local plateau_lu = { }
    for i = 5, taille_lue + 4 do
      local brute = lignes[i]
      local longueur = #brute
      local ligne_lu = { }
      for j = 1, longueur do
        ligne_lu[j] = tonumber(brute:sub(j, j))
      end
      plateau_lu[#plateau_lu + 1] = ligne_lu
    end
    if not (#plateau_lu == taille_lue) then
      return false
    end
    for _index_0 = 1, #plateau_lu do
      local ligne_lu = plateau_lu[_index_0]
      if not (#ligne_lu == taille_lue) then
        return false
      end
      for _index_1 = 1, #ligne_lu do
        local cellule = ligne_lu[_index_1]
        if not (cellule == 0 or cellule == 1 or cellule == 2) then
          return false
        end
      end
    end
    local journal_lu = { }
    for nom in (lignes[4] or ""):gmatch("[^,]+") do
      journal_lu[#journal_lu + 1] = nom
    end
    local taille_sauve = self.taille
    local plateau_sauve = self.plateau
    local joueur_sauve = self.joueur
    local captures_sauve = self.captures
    local journal_sauve, camps_sauve = self.journal, self.camps
    local passes_sauve = self.passes
    local komi_sauve = self.komi
    local vues_sauve = { }
    for cle, vue in pairs(self.vues) do
      vues_sauve[cle] = vue
    end
    self:commencer(taille_lue)
    for _index_0 = 1, #journal_lu do
      local nom = journal_lu[_index_0]
      if nom == "pass" then
        self:passer()
      else
        local x, y = self:case(nom)
        if not (x and self:verifier_coup(x, y)) then
          self.taille, self.plateau, self.joueur = taille_sauve, plateau_sauve, joueur_sauve
          self.captures = captures_sauve
          self.journal, self.camps, self.passes = journal_sauve, camps_sauve, passes_sauve
          self.komi = komi_sauve
          self.vues = vues_sauve
          return false
        end
        self:placer(x, y)
      end
    end
    self.plateau = plateau_lu
    self.joueur = joueur_lu
    self.captures = {
      tonumber(nb1),
      tonumber(nb2)
    }
    self.komi = komi_lu
    return true
  end
  _with_0.sauver = function(self)
    do
      local f = open(SAV, "w")
      if f then
        f:write(self:exporter())
        f:close()
        return true
      end
    end
  end
  _with_0.charger = function(self)
    self:commencer(9)
    do
      local f = open(SAV)
      if f then
        local texte = f:read("*a")
        f:close()
        if texte and #texte > 0 then
          self:importer(texte)
        end
      end
    end
    return self
  end
  return _with_0
end
