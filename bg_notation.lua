local char, byte
do
  local _obj_0 = string
  char, byte = _obj_0.char, _obj_0.byte
end
local concat
concat = table.concat
local Notation = { }
Notation.nom = function(x, y, lignes, depuis_haut)
  local rang = depuis_haut and y or lignes + 1 - y
  return tostring(char(96 + x)) .. tostring(rang)
end
Notation.case = function(nom, colonnes, lignes, depuis_haut)
  local lettre, chiffres = (nom or ""):match("^(%l)(%d+)$")
  if not (lettre) then
    return nil
  end
  local x = byte(lettre) - 96
  local rang = tonumber(chiffres)
  if x < 1 or x > colonnes or rang < 1 or rang > lignes then
    return nil
  end
  return x, depuis_haut and rang or lignes + 1 - rang
end
Notation.pivoter = function(c, r, colonnes, lignes)
  return colonnes + 1 - c, lignes + 1 - r
end
Notation.joindre = function(liste)
  return concat(liste, "|")
end
Notation.separer = function(texte)
  local _accum_0 = { }
  local _len_0 = 1
  for c in (texte or ""):gmatch("[^|]+") do
    _accum_0[_len_0] = c
    _len_0 = _len_0 + 1
  end
  return _accum_0
end
Notation.LIBELLE_DERNIER_COUP = "Dernier coup : "
Notation.ligne_dernier_coup = function(texte)
  if not (texte and texte ~= "") then
    return nil
  end
  return Notation.LIBELLE_DERNIER_COUP .. texte
end
return Notation
