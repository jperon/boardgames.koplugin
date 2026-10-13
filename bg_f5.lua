local concat
concat = table.concat
local lower
lower = string.lower
local F5 = { }
local Notation = require("bg_notation")
local COLONNES, LIGNES = 8, 8
F5.exporter = function(coups)
  return concat((function()
    local _accum_0 = { }
    local _len_0 = 1
    local _list_0 = coups or { }
    for _index_0 = 1, #_list_0 do
      local nom = _list_0[_index_0]
      _accum_0[_len_0] = tostring(nom):lower()
      _len_0 = _len_0 + 1
    end
    return _accum_0
  end)())
end
F5.importer = function(texte)
  if not (type(texte) == "string") then
    return nil, "suite de coups illisible"
  end
  local compact = texte:lower():gsub("%s", "")
  if #compact % 2 ~= 0 then
    return nil, "suite de coups tronquée"
  end
  local coups = { }
  for i = 1, #compact, 2 do
    local nom = compact:sub(i, i + 1)
    if not ((nom:match("^%a%d+$")) and Notation.case(nom, COLONNES, LIGNES, true)) then
      return nil, "nom de case invalide : " .. tostring(nom)
    end
    coups[#coups + 1] = nom
  end
  return coups
end
F5.COLONNES = COLONNES
F5.LIGNES = LIGNES
return F5
