local char
char = string.char
local concat, insert, sort
do
  local _obj_0 = table
  concat, insert, sort = _obj_0.concat, _obj_0.insert, _obj_0.sort
end
local Fen = { }
local blanc, noir = 1, 2
local lettres = {
  P = "P",
  C = "N",
  T = "R",
  F = "B",
  D = "Q",
  R = "K"
}
local inverses = {
  P = "P",
  N = "C",
  R = "T",
  B = "F",
  Q = "D",
  K = "R"
}
local glyphes_blancs = {
  K = "♔",
  Q = "♕",
  R = "♖",
  B = "♗",
  N = "♘",
  P = "♙"
}
local glyphes_noirs = {
  K = "♚",
  Q = "♛",
  R = "♜",
  B = "♝",
  N = "♞",
  P = "♟"
}
local VIDE = "□"
local glyphe
glyphe = function(lettre, couleur)
  local table = couleur == noir and glyphes_noirs or glyphes_blancs
  return table[lettre] or VIDE
end
local case_depuis_nom
case_depuis_nom = function(nom)
  if not (type(nom) == "string") then
    return nil
  end
  local f, r = nom:match("^([a-h])([1-8])$")
  if not (f and r) then
    return nil
  end
  return {
    f:byte() - 96,
    9 - tonumber(r)
  }
end
local droits_shredder
droits_shredder = function(jeu)
  local texte = ""
  local _list_0 = {
    blanc,
    noir
  }
  for _index_0 = 1, #_list_0 do
    local couleur = _list_0[_index_0]
    local cols = { }
    local droits = jeu.droits_roque and jeu.droits_roque[couleur]
    for col in pairs((droits or { })) do
      insert(cols, col)
    end
    sort(cols, function(a, b)
      return a > b
    end)
    for _index_1 = 1, #cols do
      local col = cols[_index_1]
      local lettre = char(col + 96)
      if couleur == blanc then
        lettre = lettre:upper()
      end
      texte = texte .. lettre
    end
  end
  return texte
end
local droits_classiques
droits_classiques = function(jeu)
  local texte = ""
  local _list_0 = {
    blanc,
    noir
  }
  for _index_0 = 1, #_list_0 do
    local _continue_0 = false
    repeat
      local couleur = _list_0[_index_0]
      local dos = couleur == blanc and 8 or 1
      local roi = jeu.roi and jeu.roi[couleur]
      if not (roi and roi.position) then
        _continue_0 = true
        break
      end
      if not (roi.position[1] == 5 and roi.position[2] == dos) then
        _continue_0 = true
        break
      end
      if roi:bouge() then
        _continue_0 = true
        break
      end
      local _list_1 = {
        {
          8,
          "K"
        },
        {
          1,
          "Q"
        }
      }
      for _index_1 = 1, #_list_1 do
        local _continue_1 = false
        repeat
          local paire = _list_1[_index_1]
          local col, lettre = paire[1], paire[2]
          local tour = jeu.plateau and jeu.plateau[dos] and jeu.plateau[dos][col]
          if not (tour and tour._let == "T" and tour.couleur == couleur) then
            _continue_1 = true
            break
          end
          if tour:bouge() then
            _continue_1 = true
            break
          end
          if couleur == noir then
            lettre = lettre:lower()
          end
          texte = texte .. lettre
          _continue_1 = true
        until true
        if not _continue_1 then
          break
        end
      end
      _continue_0 = true
    until true
    if not _continue_0 then
      break
    end
  end
  return texte
end
local case_ep
case_ep = function(jeu)
  local pion = jeu.prise_en_passant
  if not (pion and pion._let == "P" and pion.position) then
    return "-"
  end
  local x, y
  do
    local _obj_0 = pion.position
    x, y = _obj_0[1], _obj_0[2]
  end
  local cible = pion.couleur == blanc and y + 1 or y - 1
  if cible < 1 or cible > 8 then
    return "-"
  end
  return tostring(char(x + 96)) .. tostring(9 - cible)
end
Fen.champ_droits = function(jeu)
  local texte
  if jeu and jeu.chess960 then
    texte = droits_shredder(jeu)
  else
    texte = droits_classiques(jeu or { })
  end
  if texte == "" then
    return "-"
  else
    return texte
  end
end
Fen.exporter = function(jeu, opts)
  opts = opts or { }
  if not (jeu and jeu.plateau) then
    return nil
  end
  local rangs = { }
  for rang = 8, 1, -1 do
    local ligne = jeu.plateau[9 - rang] or { }
    local texte, vides = "", 0
    for x = 1, 8 do
      local _continue_0 = false
      repeat
        local p = ligne[x]
        if not (p and p._let and lettres[p._let]) then
          vides = vides + 1
          _continue_0 = true
          break
        end
        if vides > 0 then
          texte = texte .. tostring(vides)
          vides = 0
        end
        local lettre = lettres[p._let]
        if p.couleur == noir then
          lettre = lettre:lower()
        end
        texte = texte .. lettre
        _continue_0 = true
      until true
      if not _continue_0 then
        break
      end
    end
    if vides > 0 then
      texte = texte .. tostring(vides)
    end
    rangs[#rangs + 1] = texte
  end
  local trait = jeu.joueur == noir and "b" or "w"
  local demi = tonumber(opts.demi_coups) or 0
  local numero = tonumber(opts.numero) or 1
  return tostring(concat(rangs, '/')) .. " " .. tostring(trait) .. " " .. tostring(Fen.champ_droits(jeu)) .. " " .. tostring(case_ep(jeu)) .. " " .. tostring(demi) .. " " .. tostring(numero)
end
Fen.exporter_depart_960 = function(chaine)
  if not (type(chaine) == "string" and #chaine == 8) then
    return nil
  end
  local blancs, noirs = "", ""
  for i = 1, 8 do
    local c = chaine:sub(i, i)
    if not (glyphes_blancs[c]) then
      return nil
    end
    blancs = blancs .. c
    noirs = noirs .. c:lower()
  end
  local colonnes = ""
  for i = 8, 1, -1 do
    if chaine:sub(i, i) == "R" then
      colonnes = colonnes .. char(i + 96)
    end
  end
  local droits
  if colonnes == "" then
    droits = "-"
  else
    droits = tostring(colonnes:upper()) .. tostring(colonnes)
  end
  return tostring(noirs) .. "/pppppppp/8/8/8/8/PPPPPPPP/" .. tostring(blancs) .. " w " .. tostring(droits) .. " - 0 1"
end
local cases_plateau
cases_plateau = function(plateau)
  local cases = { }
  for y = 1, 8 do
    local ligne = plateau and plateau[y]
    local rangee = { }
    for x = 1, 8 do
      local p = ligne and ligne[x]
      if p and p._let and lettres[p._let] then
        rangee[x] = {
          lettre = lettres[p._let],
          couleur = p.couleur
        }
      end
    end
    cases[y] = rangee
  end
  return cases
end
local lire_droits
lire_droits = function(champ, cases)
  local droits = {
    [blanc] = { },
    [noir] = { }
  }
  local fichiers = false
  for i = 1, #champ do
    local _continue_0 = false
    repeat
      local c = champ:sub(i, i)
      if c == "-" then
        _continue_0 = true
        break
      end
      local couleur = c == c:upper() and blanc or noir
      local dos = couleur == blanc and 8 or 1
      local col = nil
      if c == "K" or c == "k" or c == "Q" or c == "q" then
        local roi_x = nil
        for x = 1, 8 do
          local p = cases[dos] and cases[dos][x]
          if p and p.lettre == "K" and p.couleur == couleur then
            roi_x = x
          end
        end
        if not (roi_x) then
          _continue_0 = true
          break
        end
        local cote_h = c == "K" or c == "k"
        for x = 1, 8 do
          local _continue_1 = false
          repeat
            local p = cases[dos] and cases[dos][x]
            if not (p and p.lettre == "R" and p.couleur == couleur) then
              _continue_1 = true
              break
            end
            if cote_h then
              if x > roi_x and (col == nil or x > col) then
                col = x
              end
            else
              if x < roi_x and (col == nil or x < col) then
                col = x
              end
            end
            _continue_1 = true
          until true
          if not _continue_1 then
            break
          end
        end
      else
        fichiers = true
        local f = c:lower():byte() - 96
        if not (f >= 1 and f <= 8) then
          _continue_0 = true
          break
        end
        local p = cases[dos] and cases[dos][f]
        if not (p and p.lettre == "R" and p.couleur == couleur) then
          _continue_0 = true
          break
        end
        col = f
      end
      if col then
        droits[couleur][col] = true
      end
      _continue_0 = true
    until true
    if not _continue_0 then
      break
    end
  end
  return droits, fichiers
end
Fen.lire_droits = function(champ, plateau)
  return lire_droits((champ or ""), cases_plateau(plateau))
end
Fen.analyser = function(texte)
  if not (type(texte) == "string" and texte:match("%S")) then
    return nil, "FEN vide"
  end
  local champs
  do
    local _accum_0 = { }
    local _len_0 = 1
    for c in texte:gmatch("%S+") do
      _accum_0[_len_0] = c
      _len_0 = _len_0 + 1
    end
    champs = _accum_0
  end
  if #champs < 2 then
    return nil, "FEN incomplet : plateau et trait attendus"
  end
  local rangs
  do
    local _accum_0 = { }
    local _len_0 = 1
    for r in champs[1]:gmatch("[^/]+") do
      _accum_0[_len_0] = r
      _len_0 = _len_0 + 1
    end
    rangs = _accum_0
  end
  if #rangs ~= 8 then
    return nil, "FEN : huit rangees attendues, " .. tostring(#rangs) .. " lues"
  end
  local cases = { }
  for i, rang in ipairs(rangs) do
    local x = 0
    local ligne = { }
    for j = 1, #rang do
      local c = rang:sub(j, j)
      if c:match("%d") then
        local n = tonumber(c)
        if n < 1 or n > 8 then
          return nil, "FEN : chiffre invalide « " .. tostring(c) .. " »"
        end
        x = x + n
      else
        local lettre = inverses[c:upper()]
        if not (lettre) then
          return nil, "FEN : piece inconnue « " .. tostring(c) .. " »"
        end
        x = x + 1
        if x > 8 then
          return nil, "FEN : rangee " .. tostring(9 - i) .. " trop longue"
        end
        ligne[x] = {
          lettre = c:upper(),
          couleur = c == c:upper() and blanc or noir
        }
      end
    end
    if x ~= 8 then
      return nil, "FEN : rangee " .. tostring(9 - i) .. " de longueur " .. tostring(x)
    end
    cases[i] = ligne
  end
  local trait = champs[2]:lower()
  if not (trait == "w" or trait == "b") then
    return nil, "FEN : trait illisible « " .. tostring(champs[2]) .. " »"
  end
  local droits, fichiers = lire_droits((champs[3] or "-"), cases)
  local pep = nil
  if champs[4] and champs[4] ~= "-" then
    pep = case_depuis_nom(champs[4])
    if not (pep) then
      return nil, "FEN : case en passant illisible « " .. tostring(champs[4]) .. " »"
    end
  end
  local lignes = { }
  for k = 1, 8 do
    local ligne = cases[9 - k] or { }
    local texte_ligne = ""
    for x = 1, 8 do
      local p = ligne[x]
      texte_ligne = texte_ligne .. (function()
        if p then
          return glyphe(p.lettre, p.couleur)
        else
          return VIDE
        end
      end)()
    end
    lignes[k] = texte_ligne
  end
  return {
    cases = cases,
    lignes = lignes,
    joueur = trait == "b" and noir or blanc,
    droits = droits,
    fichiers = fichiers,
    pep = pep,
    demi_coups = tonumber(champs[5]) or 0,
    numero = tonumber(champs[6]) or 1
  }
end
Fen.chaine_960 = function(analyse)
  if not (analyse and analyse.cases) then
    return nil
  end
  if not (analyse.cases[8] and analyse.cases[1]) then
    return nil
  end
  local compte = { }
  local chaine = ""
  for x = 1, 8 do
    local p = analyse.cases[8][x]
    local n = analyse.cases[1][x]
    if not (p and n and p.couleur == blanc and n.couleur == noir) then
      return nil
    end
    if not (p.lettre == n.lettre) then
      return nil
    end
    chaine = chaine .. p.lettre
    compte[p.lettre] = (compte[p.lettre] or 0) + 1
  end
  if not (compte.K == 1 and compte.Q == 1 and compte.R == 2) then
    return nil
  end
  if not (compte.B == 2 and compte.N == 2) then
    return nil
  end
  return chaine
end
local CLASSIQUE_960 = "RNBQKBNR"
Fen.charger = function(jeu, texte, opts)
  opts = opts or { }
  local analyse, err = Fen.analyser(texte)
  if not (analyse) then
    return nil, err
  end
  local chaine = Fen.chaine_960(analyse)
  local chess960 = opts.chess960
  if chess960 == nil then
    chess960 = analyse.fichiers or (chaine ~= nil and chaine ~= CLASSIQUE_960)
  end
  jeu.chess960 = chess960 and true or false
  jeu.chaine_960 = opts.chaine or chaine
  jeu.historique = { }
  jeu.coups_uci = { }
  jeu.joueur = analyse.joueur
  jeu.piece = nil
  jeu.depart = nil
  jeu.a_promouvoir = nil
  jeu.clics_piece = 0
  jeu.message = ""
  jeu.prise_en_passant = nil
  jeu:creer_plateau(analyse.lignes)
  if jeu.chess960 then
    jeu.droits_roque = analyse.droits
    jeu.origines_tours = {
      [blanc] = { },
      [noir] = { }
    }
    local _list_0 = {
      blanc,
      noir
    }
    for _index_0 = 1, #_list_0 do
      local couleur = _list_0[_index_0]
      local dos = couleur == blanc and 8 or 1
      for x = 1, 8 do
        local p = jeu.plateau[dos] and jeu.plateau[dos][x]
        if p and p._let == "T" and p.couleur == couleur then
          insert(jeu.origines_tours[couleur], x)
        end
      end
    end
  else
    jeu.droits_roque = nil
    jeu.origines_tours = nil
  end
  if analyse.pep then
    local px, py
    do
      local _obj_0 = analyse.pep
      px, py = _obj_0[1], _obj_0[2]
    end
    local y_pion = analyse.joueur == noir and py - 1 or py + 1
    local pion = jeu.plateau[y_pion] and jeu.plateau[y_pion][px]
    if pion and pion._let == "P" then
      jeu.prise_en_passant = pion
    end
  end
  return true
end
return Fen
