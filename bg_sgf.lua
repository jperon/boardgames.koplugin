local char, byte, lower
do
  local _obj_0 = string
  char, byte, lower = _obj_0.char, _obj_0.byte, _obj_0.lower
end
local concat, insert
do
  local _obj_0 = table
  concat, insert = _obj_0.concat, _obj_0.insert
end
local Sgf = { }
local TAILLES = {
  ["9"] = true,
  ["13"] = true,
  ["19"] = true
}
Sgf.lettre = function(x)
  return char(96 + x)
end
Sgf.lettre_locale = function(x)
  return char(96 + (x > 8 and x + 1 or x))
end
Sgf.rang_sgf = function(rang, taille)
  local index = taille + 1 - rang
  if not (index >= 1 and index <= taille) then
    return nil
  end
  return char(96 + index)
end
Sgf.vers_sgf = function(nom, taille)
  nom = tostring(nom or "")
  if nom == "pass" then
    return ""
  end
  local lettre, chiffres = nom:lower():match("^(%a)(%d+)$")
  if not (lettre and #chiffres >= 1) then
    return nil
  end
  local index = byte(lettre) - 96
  if index == 9 then
    return nil
  end
  local x = index > 9 and index - 1 or index
  local rang = tonumber(chiffres)
  if not (x and rang and x >= 1 and x <= taille and rang >= 1 and rang <= taille) then
    return nil
  end
  local lettre_sgf = Sgf.lettre(x)
  local ligne_sgf = Sgf.rang_sgf(rang, taille)
  return tostring(lettre_sgf) .. tostring(ligne_sgf)
end
Sgf.depuis_sgf = function(coord, taille)
  coord = tostring(coord or "")
  if coord == "" then
    return "pass"
  end
  if (coord == "tt") and taille <= 19 then
    return "pass"
  end
  if not (#coord == 2) then
    return nil
  end
  local c1 = coord:sub(1, 1)
  local c2 = coord:sub(2, 2)
  if not ((c1 >= "a" and c1 <= "z") and (c2 >= "a" and c2 <= "z")) then
    return nil
  end
  local x = byte(c1) - 96
  local ligne = byte(c2) - 96
  if x < 1 or x > taille or ligne < 1 or ligne > taille then
    return nil
  end
  local lettre_locale = Sgf.lettre_locale(x)
  local rang_local = taille + 1 - ligne
  return tostring(lettre_locale) .. tostring(rang_local)
end
Sgf.nom_case = function(x, r, taille)
  local lettre_locale = Sgf.lettre_locale(x)
  return tostring(lettre_locale) .. tostring(taille + 1 - r)
end
local echapper
echapper = function(valeur)
  valeur = tostring(valeur or "")
  valeur = valeur:gsub("\\", "\\\\")
  return valeur:gsub("]", "\\]")
end
local komi_texte
komi_texte = function(komi)
  if komi == nil then
    return nil
  end
  if type(komi) == "number" then
    return string.format("%g", komi)
  else
    return tostring(komi)
  end
end
local resultat_sgf
resultat_sgf = function(resultat)
  if not (type(resultat) == "string") then
    return nil
  end
  if resultat == "" or resultat == "*" then
    return nil
  end
  if resultat == "1-0" then
    return "B+"
  end
  if resultat == "0-1" then
    return "W+"
  end
  if resultat == "1/2-1/2" then
    return "0"
  end
  return "0"
end
Sgf.exporter = function(partie)
  if not (type(partie) == "table") then
    return nil, "partie SGF invalide"
  end
  local coups = partie.coups or { }
  if not (type(coups) == "table") then
    return nil, "partie SGF invalide : liste de coups"
  end
  local taille = tonumber(partie.taille)
  if not (taille and TAILLES[tostring(taille)]) then
    return nil, "taille de goban non prise en charge : " .. tostring(tostring(partie.taille))
  end
  local morceaux = {
    "(;GM[1]FF[4]CA[UTF-8]SZ[" .. tostring(taille) .. "]"
  }
  local komi = komi_texte(partie.komi)
  if komi then
    morceaux[#morceaux + 1] = "KM[" .. tostring(komi) .. "]"
  end
  morceaux[#morceaux + 1] = "RU[Chinese]"
  if partie.noir and tostring(partie.noir) ~= "" then
    morceaux[#morceaux + 1] = "PB[" .. tostring(echapper(partie.noir)) .. "]"
  end
  if partie.blanc and tostring(partie.blanc) ~= "" then
    morceaux[#morceaux + 1] = "PW[" .. tostring(echapper(partie.blanc)) .. "]"
  end
  local re = resultat_sgf(partie.resultat)
  if re then
    morceaux[#morceaux + 1] = "RE[" .. tostring(re) .. "]"
  end
  for i, nom in ipairs(coups) do
    local couleur = i % 2 == 1 and "B" or "W"
    local coord = Sgf.vers_sgf(nom, taille)
    if coord == nil then
      return nil, "case invalide : " .. tostring(tostring(nom))
    end
    morceaux[#morceaux + 1] = ";" .. tostring(couleur) .. "[" .. tostring(coord) .. "]"
  end
  morceaux[#morceaux + 1] = ")"
  return concat(morceaux)
end
Sgf.importer = function(texte)
  if not (type(texte) == "string") then
    return nil, "texte SGF vide"
  end
  if not (texte:match("%S")) then
    return nil, "texte SGF vide"
  end
  local t = texte:gsub("\\\r?\n", "")
  local n = #t
  local p = 1
  local sauter_blancs
  sauter_blancs = function()
    while p <= n and t:sub(p, p):match("%s") do
      p = p + 1
    end
  end
  local valeur
  valeur = function()
    if not (t:sub(p, p) == "[") then
      return ""
    end
    p = p + 1
    local morceaux = { }
    while true do
      if p > n then
        return nil, "valeur SGF non fermee"
      end
      local c = t:sub(p, p)
      p = p + 1
      if c == "\\" then
        if p > n then
          return nil, "echappement SGF incomplet"
        end
        morceaux[#morceaux + 1] = t:sub(p, p)
        p = p + 1
      elseif c == "]" then
        break
      else
        morceaux[#morceaux + 1] = c
      end
    end
    return concat(morceaux)
  end
  local noeud
  noeud = function()
    if not (t:sub(p, p) == ";") then
      return nil, "noeud SGF attendu (position " .. tostring(p) .. ")"
    end
    p = p + 1
    local props = { }
    while true do
      sauter_blancs()
      local c = t:sub(p, p)
      if not (c and c:match("[%a]")) then
        break
      end
      local debut = p
      while p <= n and t:sub(p, p):match("[%a%d]") do
        p = p + 1
      end
      local cle = t:sub(debut, p - 1)
      sauter_blancs()
      local v, err = valeur()
      if err then
        return nil, err
      end
      insert(props, {
        cle = cle,
        valeur = v
      })
    end
    return props
  end
  local sauter_groupe
  sauter_groupe = function(p)
    local profondeur, crochets = 0, 0
    while p <= n do
      local c = t:sub(p, p)
      if c == "\\" then
        p = p + 2
      elseif crochets > 0 then
        if c == "[" then
          crochets = crochets + 1
        end
        if c == "]" then
          crochets = crochets - 1
        end
        p = p + 1
      elseif c == "(" then
        profondeur = profondeur + 1
        p = p + 1
      elseif c == ")" then
        profondeur = profondeur - 1
        p = p + 1
        if profondeur == 0 then
          break
        end
      else
        p = p + 1
      end
    end
    return p
  end
  if not (t:match("^%s*%(")) then
    return nil, "texte SGF illisible : aucune collection de noeuds"
  end
  sauter_blancs()
  if t:sub(p, p) == "(" then
    p = p + 1
  end
  local coups = { }
  local taille, komi, resultat, noir, blanc = nil, nil, "*", nil, nil
  local nb_noeuds = 0
  local refuse = nil
  while true do
    sauter_blancs()
    local c = t:sub(p, p)
    if c == "" or c == ")" then
      break
    end
    if c == ")" then
      p = p + 1
    end
    local props, err = noeud()
    if err then
      refuse = err
      break
    end
    nb_noeuds = nb_noeuds + 1
    for _index_0 = 1, #props do
      local pr = props[_index_0]
      local cle = pr.cle
      local v = pr.valeur
      local _exp_0 = cle
      if "SZ" == _exp_0 then
        if taille == nil then
          taille = v
          if not TAILLES[v] then
            refuse = "taille de goban non prise en charge : SZ[" .. tostring(v) .. "]"
          end
        end
      elseif "KM" == _exp_0 then
        komi = komi or tonumber(v)
      elseif "GM" == _exp_0 then
        if v ~= "1" and refuse == nil then
          refuse = "jeu SGF non pris en charge : GM[" .. tostring(v) .. "] (go attendu)"
        end
      elseif "PB" == _exp_0 then
        noir = noir or v
      elseif "PW" == _exp_0 then
        blanc = blanc or v
      elseif "AB" == _exp_0 or "AW" == _exp_0 or "AE" == _exp_0 then
        if refuse == nil then
          refuse = "parties à handicap non prises en charge (" .. tostring(cle) .. ")"
        end
      elseif "HA" == _exp_0 then
        if refuse == nil and (tonumber(v or 0)) > 1 then
          refuse = "parties à handicap non prises en charge (HA[" .. tostring(v) .. "])"
        end
      elseif "RE" == _exp_0 then
        local re = v:lower()
        if re:match("^b%+") then
          resultat = "1-0"
        elseif re:match("^w%+") then
          resultat = "0-1"
        elseif re == "0" or re == "draw" or re == "jigo" then
          resultat = "1/2-1/2"
        else
          resultat = "*"
        end
      elseif "B" == _exp_0 or "W" == _exp_0 then
        if refuse == nil then
          local nom = Sgf.depuis_sgf((v:lower()), tonumber(taille) or 19)
          if nom == nil then
            refuse = "coordonnée hors goban : " .. tostring(v)
          else
            insert(coups, nom)
          end
        end
      end
    end
    if refuse then
      break
    end
    sauter_blancs()
    while t:sub(p, p) == "(" do
      p = sauter_groupe(p)
    end
  end
  if refuse then
    return nil, refuse
  end
  if nb_noeuds == 0 then
    return nil, "texte SGF illisible : aucun noeud"
  end
  if taille ~= nil and not TAILLES[tostring(taille)] then
    return nil, "taille de goban non prise en charge : SZ[" .. tostring(taille) .. "]"
  end
  return {
    coups = coups,
    taille = tonumber(taille) or 19,
    komi = komi,
    resultat = resultat,
    noir = noir,
    blanc = blanc
  }
end
return Sgf
