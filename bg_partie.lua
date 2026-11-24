local concat
concat = table.concat
local Partie = { }
local Notation = require("bg_notation")
local RESULTATS = {
  "1-0",
  "0-1",
  "1/2-1/2",
  "*"
}
Partie.RESULTATS = RESULTATS
Partie.resultat_connu = function(r)
  for _index_0 = 1, #RESULTATS do
    local v = RESULTATS[_index_0]
    if v == r then
      return true
    end
  end
  return false
end
local echapper
echapper = function(s)
  s = tostring(s)
  s = s:gsub("\\", "\\\\")
  s = s:gsub('"', '\\"')
  s = s:gsub("]", "\\]")
  return s
end
local defaire
defaire = function(s)
  local sortie, i, n = { }, 1, #s
  while i <= n do
    local c = s:sub(i, i)
    if c == "\\" and i < n then
      i = i + 1
      sortie[#sortie + 1] = s:sub(i, i)
    else
      sortie[#sortie + 1] = c
    end
    i = i + 1
  end
  return concat(sortie)
end
Partie.nouvelle = function(champs)
  champs = champs or { }
  local p = {
    coups = { },
    config = { }
  }
  for cle, valeur in pairs(champs) do
    local _continue_0 = false
    repeat
      if cle == "coups" or cle == "config" then
        _continue_0 = true
        break
      end
      p[cle] = valeur
      _continue_0 = true
    until true
    if not _continue_0 then
      break
    end
  end
  if champs.coups then
    do
      local _accum_0 = { }
      local _len_0 = 1
      local _list_0 = champs.coups
      for _index_0 = 1, #_list_0 do
        local v = _list_0[_index_0]
        _accum_0[_len_0] = v
        _len_0 = _len_0 + 1
      end
      p.coups = _accum_0
    end
  end
  for cle, valeur in pairs(champs.config or { }) do
    p.config[cle] = valeur
  end
  if not (p.resultat and Partie.resultat_connu(p.resultat)) then
    p.resultat = "*"
  end
  return p
end
Partie.serialiser = function(partie)
  local p = Partie.nouvelle(partie)
  local lignes = { }
  local entete
  entete = function(cle, valeur)
    lignes[#lignes + 1] = "[" .. tostring(cle) .. " \"" .. tostring(echapper(valeur)) .. "\"]"
  end
  entete("Jeu", p.jeu)
  if p.date then
    entete("Date", p.date)
  end
  if p.blancs then
    entete("Blancs", p.blancs)
  end
  if p.noirs then
    entete("Noirs", p.noirs)
  end
  entete("Resultat", p.resultat)
  if p.config.machine ~= nil then
    entete("Machine", p.config.machine and "1" or "0")
  end
  if p.config.joueur ~= nil then
    entete("Joueur", p.config.joueur)
  end
  if p.config.niveau ~= nil then
    entete("Niveau", p.config.niveau)
  end
  if p.config.taille ~= nil then
    entete("Taille", p.config.taille)
  end
  if p.config.komi ~= nil then
    entete("Komi", p.config.komi)
  end
  if p.config.terrain ~= nil then
    entete("Terrain", p.config.terrain)
  end
  if p.config.graine ~= nil then
    entete("Graine", p.config.graine)
  end
  if p.config.relief ~= nil then
    entete("Relief", p.config.relief)
  end
  if p.config.origine1 ~= nil then
    entete("Origine1", p.config.origine1)
  end
  if p.config.origine2 ~= nil then
    entete("Origine2", p.config.origine2)
  end
  lignes[#lignes + 1] = "Coups " .. tostring(Notation.joindre(p.coups))
  return concat(lignes, "\n")
end
Partie.parser = function(texte)
  local p = {
    resultat = "*",
    config = { },
    coups = { }
  }
  local a_jeu = false
  for brute in tostring(texte or ""):gmatch("[^\n]+") do
    local ligne = brute:gsub("\r+$", "")
    if ligne:match("^%s*%[") then
      local cle, valeur = ligne:match("^%s*%[([^%s]+)%s+\"(.*)\"%]%s*$")
      if cle then
        valeur = defaire(valeur)
        if cle == "Jeu" then
          a_jeu = true
          p.jeu = valeur
        else
          if cle == "Date" then
            p.date = valeur
          else
            if cle == "Blancs" then
              p.blancs = valeur
            else
              if cle == "Noirs" then
                p.noirs = valeur
              else
                if cle == "Resultat" then
                  p.resultat = valeur
                else
                  if cle == "Machine" then
                    p.config.machine = valeur == "1"
                  else
                    if cle == "Joueur" then
                      p.config.joueur = tonumber(valeur)
                    else
                      if cle == "Niveau" then
                        p.config.niveau = tonumber(valeur)
                      else
                        if cle == "Taille" then
                          p.config.taille = tonumber(valeur)
                        else
                          if cle == "Komi" then
                            p.config.komi = tonumber(valeur)
                          else
                            if cle == "Terrain" then
                              p.config.terrain = tonumber(valeur) or valeur
                            else
                              if cle == "Graine" then
                                p.config.graine = tonumber(valeur) or valeur
                              else
                                if cle == "Relief" then
                                  p.config.relief = valeur
                                else
                                  if cle == "Origine1" then
                                    p.config.origine1 = valeur
                                  else
                                    if cle == "Origine2" then
                                      p.config.origine2 = valeur
                                    end
                                  end
                                end
                              end
                            end
                          end
                        end
                      end
                    end
                  end
                end
              end
            end
          end
        end
      end
    else
      do
        local reste = ligne:match("^%s*Coups%s*(.*)$")
        if reste then
          p.coups = Notation.separer(reste)
        end
      end
    end
  end
  if not (a_jeu and p.jeu and #p.jeu > 0) then
    return nil, "en-tête [Jeu] absent"
  end
  if not (Partie.resultat_connu(p.resultat)) then
    p.resultat = "*"
  end
  return p
end
return Partie
