local concat
concat = table.concat
local ceil, floor
do
  local _obj_0 = math
  ceil, floor = _obj_0.ceil, _obj_0.floor
end
local Notation = require("bg_notation")
local Checkers = require("bg_checkers")
local AiCheckers = require("ai_checkers")
local Pdn = { }
Pdn.numero = function(x, y, taille)
  if not (x and y and taille and taille % 2 == 0) then
    return nil
  end
  if x < 1 or x > taille or y < 1 or y > taille then
    return nil
  end
  if not ((x + y) % 2 == 1) then
    return nil
  end
  return (y - 1) * floor(taille / 2) + ceil(x / 2)
end
Pdn.case = function(n, taille)
  if not (type(n) == "number" and taille and taille % 2 == 0) then
    return nil
  end
  local par_ligne = floor(taille / 2)
  if n < 1 or n > par_ligne * taille then
    return nil
  end
  local y = floor((n - 1) / par_ligne) + 1
  local i = (n - 1) % par_ligne + 1
  return ((function()
    if y % 2 == 1 then
      return 2 * i
    else
      return 2 * i - 1
    end
  end)()), y
end
local moteur
moteur = function(taille)
  return Checkers({
    board_size = taille,
    king_flying = taille == 10,
    pawn_captures_backward = taille == 10
  })
end
local compter
compter = function(m)
  local n = 0
  for y = 1, m.board_size do
    for x = 1, m.board_size do
      if m:get_piece(x, y) then
        n = n + 1
      end
    end
  end
  return n
end
local resultats = {
  ["1-0"] = true,
  ["0-1"] = true,
  ["1/2-1/2"] = true
}
local echapper
echapper = function(v)
  local s = tostring(v or "")
  s = s:gsub("\\", "\\\\")
  return s:gsub('"', '\\"')
end
local ORDRE_ENTETES = {
  "Event",
  "Site",
  "Date",
  "Round",
  "White",
  "Black",
  "Result"
}
Pdn.exporter = function(coups, taille, entetes)
  if not (taille == 8 or taille == 10) then
    return nil, "taille de plateau inconnue : " .. tostring(taille)
  end
  local m = moteur(taille)
  m:reset()
  local lignes = { }
  local courant = ""
  local liste = coups or { }
  for i, coup in ipairs(liste) do
    local cases
    do
      local _accum_0 = { }
      local _len_0 = 1
      for c in (coup or ""):gmatch("%S+") do
        _accum_0[_len_0] = c
        _len_0 = _len_0 + 1
      end
      cases = _accum_0
    end
    if #cases < 2 then
      return nil, "coup illisible : « " .. tostring(coup) .. " »"
    end
    local coords = { }
    for _index_0 = 1, #cases do
      local c = cases[_index_0]
      local x, y = Notation.case(c, taille, taille, false)
      if not (x) then
        return nil, "case hors plateau : « " .. tostring(c) .. " »"
      end
      coords[#coords + 1] = {
        x,
        y
      }
    end
    local avant = compter(m)
    local sx, sy
    do
      local _obj_0 = coords[1]
      sx, sy = _obj_0[1], _obj_0[2]
    end
    if not (m:select_piece(sx, sy)) then
      return nil, "coup illégal : « " .. tostring(coup) .. " »"
    end
    for k = 2, #coords do
      local mx, my
      do
        local _obj_0 = coords[k]
        mx, my = _obj_0[1], _obj_0[2]
      end
      if not (m:move(mx, my)) then
        return nil, "coup illégal : « " .. tostring(coup) .. " »"
      end
    end
    local prise = compter(m) < avant
    local s = tostring(Pdn.numero(sx, sy, taille))
    local sep
    if prise then
      sep = "x"
    else
      sep = "-"
    end
    for k = 2, #coords do
      local cx, cy
      do
        local _obj_0 = coords[k]
        cx, cy = _obj_0[1], _obj_0[2]
      end
      s = s .. (sep .. tostring(Pdn.numero(cx, cy, taille)))
    end
    courant = courant .. (((function()
      if courant == "" then
        return ""
      else
        return " "
      end
    end)()) .. s)
    if i % 2 == 0 or i == #liste then
      lignes[#lignes + 1] = tostring(floor((i + 1) / 2)) .. ". " .. tostring(courant)
      courant = ""
    end
  end
  entetes = entetes or { }
  local entete_lignes = { }
  for _index_0 = 1, #ORDRE_ENTETES do
    local cle = ORDRE_ENTETES[_index_0]
    local v = entetes[cle]
    if v then
      entete_lignes[#entete_lignes + 1] = "[" .. tostring(cle) .. " \"" .. tostring(echapper(v)) .. "\"]"
    end
  end
  entete_lignes[#entete_lignes + 1] = "[GameType \"" .. tostring((function()
    if taille == 10 then
      return "20"
    else
      return "21"
    end
  end)()) .. "\"]"
  if resultats[entetes.Result] and #lignes > 0 then
    local _update_0 = #lignes
    lignes[_update_0] = lignes[_update_0] .. " " .. tostring(entetes.Result)
  end
  local saut = "\n"
  local texte = ""
  if #lignes == 0 then
    texte = concat(entete_lignes, saut)
  else
    local tete = concat(entete_lignes, saut)
    tete = tete .. (saut .. saut)
    local corps = concat(lignes, saut)
    corps = corps .. saut
    texte = tete .. corps
  end
  return texte
end
local texte_coups
texte_coups = function(lignes)
  local sortie = { }
  local prof = 0
  for _index_0 = 1, #lignes do
    local l = lignes[_index_0]
    l = l .. "\n"
    local i = 1
    while i <= #l do
      local c = l:sub(i, i)
      if c == "{" or c == "(" then
        prof = prof + 1
      elseif c == "}" or c == ")" then
        if prof > 0 then
          prof = prof - 1
        end
      elseif c == ";" and prof == 0 then
        break
      elseif prof == 0 then
        sortie[#sortie + 1] = c
      end
      i = i + 1
    end
  end
  return concat(sortie)
end
local resoudre
resoudre = function(m, nums, est_prise)
  local position = AiCheckers.depuis_jeu(m)
  local _list_0 = position:coups()
  for _index_0 = 1, #_list_0 do
    local _continue_0 = false
    repeat
      local c = _list_0[_index_0]
      local n0 = Pdn.numero(c.depart[1], c.depart[2], m.board_size)
      if not (n0 == nums[1]) then
        _continue_0 = true
        break
      end
      local nb = #c.chemin + 1
      if #c.prises == 0 then
        if est_prise then
          _continue_0 = true
          break
        end
        local xf, yf
        do
          local _obj_0 = c.chemin[1]
          xf, yf = _obj_0[1], _obj_0[2]
        end
        if #nums == 2 and Pdn.numero(xf, yf, m.board_size) == nums[2] then
          return c
        end
      else
        if not (est_prise) then
          _continue_0 = true
          break
        end
        local xf, yf
        do
          local _obj_0 = c.chemin[#c.chemin]
          xf, yf = _obj_0[1], _obj_0[2]
        end
        if not (Pdn.numero(xf, yf, m.board_size) == nums[#nums]) then
          _continue_0 = true
          break
        end
        if #nums > 2 then
          local bon = true
          for k = 2, math.min(#nums, nb) do
            local xx, yy
            do
              local _obj_0 = c.chemin[k - 1]
              xx, yy = _obj_0[1], _obj_0[2]
            end
            if not (Pdn.numero(xx, yy, m.board_size) == nums[k]) then
              bon = false
            end
          end
          if not (bon) then
            _continue_0 = true
            break
          end
        end
        return c
      end
      _continue_0 = true
    until true
    if not _continue_0 then
      break
    end
  end
  return nil
end
Pdn.importer = function(texte, taille)
  if not (taille == 8 or taille == 10) then
    return nil, "taille de plateau inconnue : " .. tostring(taille)
  end
  if not (texte and texte:find("%S")) then
    return nil, "fichier vide"
  end
  local entetes = { }
  local lignes = { }
  for ligne in (texte .. "\n"):gmatch("([^\n]*)\n") do
    local cle, valeur = ligne:match('^%s*%[([^%s%]]+)%s+"(.-)"%]%s*$')
    if not (cle) then
      cle, valeur = ligne:match("^%s*%[([^%]]*)%]%s*$")
    end
    if cle then
      entetes[cle] = valeur or ""
    else
      lignes[#lignes + 1] = ligne
    end
  end
  local m = moteur(taille)
  m:reset()
  local coups = { }
  for mot in texte_coups(lignes):gmatch("%S+") do
    local _continue_0 = false
    repeat
      mot = mot:gsub("%$%d+", "")
      if mot == "" then
        _continue_0 = true
        break
      end
      if resultats[mot] or mot == "*" then
        break
      end
      local n = #coups + 1
      local net = mot:gsub("^%d+%.%.%.", "")
      net = net:gsub("^%d+%s*[%-%.]%s*%d+%s*%.", "")
      net = net:gsub("^%d+%.", "")
      net = net:gsub("%.$", "")
      if net == "" then
        _continue_0 = true
        break
      end
      local nums
      do
        local _accum_0 = { }
        local _len_0 = 1
        for v in net:gmatch("%d+") do
          _accum_0[_len_0] = tonumber(v)
          _len_0 = _len_0 + 1
        end
        nums = _accum_0
      end
      local seps = net:gsub("%d", "")
      if #nums < 2 or #seps ~= #nums - 1 then
        return nil, "coup illisible n°" .. tostring(n) .. " : « " .. tostring(mot) .. " »"
      end
      local est_prise = seps:find("x", 1, true)
      if est_prise then
        if seps:gsub("x", "") ~= "" then
          return nil, "coup illisible n°" .. tostring(n) .. " : « " .. tostring(mot) .. " »"
        end
      else
        if not (seps:gsub("-", "") == "") then
          return nil, "coup illisible n°" .. tostring(n) .. " : « " .. tostring(mot) .. " »"
        end
      end
      local coup = resoudre(m, nums, est_prise)
      if not (coup) then
        return nil, "coup illégal n°" .. tostring(n) .. " : « " .. tostring(mot) .. " »"
      end
      local clics = AiCheckers.depuis_jeu(m):vers_clics(coup)
      local sx, sy
      do
        local _obj_0 = clics[1]
        sx, sy = _obj_0[1], _obj_0[2]
      end
      if not (m:select_piece(sx, sy)) then
        return nil, "coup illégal n°" .. tostring(n) .. " : « " .. tostring(mot) .. " »"
      end
      local noms = {
        Notation.nom(sx, sy, taille, false)
      }
      for k = 2, #clics do
        local mx, my
        do
          local _obj_0 = clics[k]
          mx, my = _obj_0[1], _obj_0[2]
        end
        if not (m:move(mx, my)) then
          return nil, "coup illégal n°" .. tostring(n) .. " : « " .. tostring(mot) .. " »"
        end
        noms[#noms + 1] = Notation.nom(mx, my, taille, false)
      end
      coups[#coups + 1] = concat(noms, " ")
      _continue_0 = true
    until true
    if not _continue_0 then
      break
    end
  end
  return {
    entetes = entetes,
    coups = coups
  }
end
return Pdn
