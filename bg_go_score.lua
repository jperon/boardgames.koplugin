local remove
remove = table.remove
local AiGo = require("ai_go")
do
  local _with_0 = { }
  _with_0.sans_morts = function(self, plateau, morts)
    local copie = { }
    for y = 1, #plateau do
      local ligne = { }
      for x = 1, #plateau[y] do
        ligne[x] = plateau[y][x]
      end
      copie[y] = ligne
    end
    local _list_0 = morts or { }
    for _index_0 = 1, #_list_0 do
      local _des_0 = _list_0[_index_0]
      local x, y
      x, y = _des_0[1], _des_0[2]
      if x and y and copie[y] and copie[y][x] ~= nil and copie[y][x] ~= 0 then
        copie[y][x] = 0
      end
    end
    return copie
  end
  _with_0.regions = function(self, plateau)
    local taille = #plateau
    local dans
    dans = function(x, y)
      return x >= 1 and x <= taille and y >= 1 and y <= taille
    end
    local resultat = { }
    local vues = { }
    for y = 1, taille do
      vues[y] = { }
    end
    for y = 1, taille do
      for x = 1, taille do
        local _continue_0 = false
        repeat
          if not (plateau[y][x] == 0) then
            _continue_0 = true
            break
          end
          if vues[y][x] then
            _continue_0 = true
            break
          end
          local cases, bordure = { }, {
            [1] = false,
            [2] = false
          }
          local pile = {
            {
              x,
              y
            }
          }
          vues[y][x] = true
          while #pile > 0 do
            local sommet = remove(pile)
            local cx, cy = sommet[1], sommet[2]
            cases[#cases + 1] = {
              cx,
              cy
            }
            for nx = cx - 1, cx + 1 do
              for ny = cy - 1, cy + 1 do
                local _continue_1 = false
                repeat
                  if not ((nx == cx and ny ~= cy) or (nx ~= cx and ny == cy)) then
                    _continue_1 = true
                    break
                  end
                  if not (dans(nx, ny)) then
                    _continue_1 = true
                    break
                  end
                  local couleur = plateau[ny][nx]
                  if couleur == 0 then
                    if not (vues[ny][nx]) then
                      vues[ny][nx] = true
                      pile[#pile + 1] = {
                        nx,
                        ny
                      }
                    end
                  else
                    bordure[couleur] = true
                  end
                  _continue_1 = true
                until true
                if not _continue_1 then
                  break
                end
              end
            end
          end
          resultat[#resultat + 1] = {
            cases = cases,
            bordure = bordure
          }
          _continue_0 = true
        until true
        if not _continue_0 then
          break
        end
      end
    end
    return resultat
  end
  _with_0.score = function(self, plateau, komi, morts)
    if komi == nil then
      komi = AiGo.KOMI
    end
    plateau = self:sans_morts(plateau, morts)
    local taille = #plateau
    local pierres = {
      0,
      0,
      0
    }
    for y = 1, taille do
      for x = 1, taille do
        local couleur = plateau[y][x]
        if couleur == 1 or couleur == 2 then
          local _update_0 = couleur
          pierres[_update_0] = pierres[_update_0] + 1
        end
      end
    end
    local territoire = {
      0,
      0,
      0
    }
    local _list_0 = self:regions(plateau)
    for _index_0 = 1, #_list_0 do
      local region = _list_0[_index_0]
      local bordure = region.bordure
      if bordure[1] and not bordure[2] then
        local _update_0 = 1
        territoire[_update_0] = territoire[_update_0] + #region.cases
      else
        if bordure[2] and not bordure[1] then
          local _update_0 = 2
          territoire[_update_0] = territoire[_update_0] + #region.cases
        end
      end
    end
    local noir = pierres[1] + territoire[1]
    local blanc = pierres[2] + territoire[2] + (komi or 0)
    local vainqueur
    if noir > blanc then
      vainqueur = 1
    else
      if blanc > noir then
        vainqueur = 2
      else
        vainqueur = 0
      end
    end
    return {
      noir = noir,
      blanc = blanc,
      territoire_noir = territoire[1],
      territoire_blanc = territoire[2],
      pierres_noir = pierres[1],
      pierres_blanc = pierres[2],
      vainqueur = vainqueur
    }
  end
  return _with_0
end
