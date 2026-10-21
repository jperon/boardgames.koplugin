local floor
floor = math.floor
local char
char = string.char
local concat, insert, sort
do
  local _obj_0 = table
  concat, insert, sort = _obj_0.concat, _obj_0.insert, _obj_0.sort
end
local CoupsUci = require("coups_uci")
local Fen = require("bg_fen")
local bg_echecs = require("bg_echecs")
local Pgn = { }
local blanc = 1
local lettres = {
  C = "N",
  T = "R",
  F = "B",
  D = "Q",
  R = "K",
  P = ""
}
local lettres_inverses = {
  N = "C",
  R = "T",
  B = "F",
  Q = "D",
  K = "R"
}
local promotions = {
  q = "Q",
  r = "R",
  b = "B",
  n = "N"
}
local ordre_entetes = {
  "Event",
  "Site",
  "Date",
  "Round",
  "Variant",
  "SetUp",
  "FEN",
  "White",
  "Black",
  "Result"
}
local largeur = 80
local champs_etat = {
  ["plateau"] = true,
  ["joueur"] = true,
  ["piece"] = true,
  ["depart"] = true,
  ["a_promouvoir"] = true,
  ["clics_piece"] = true,
  ["prise_en_passant"] = true,
  ["message"] = true,
  ["sans_verification"] = true,
  ["roi"] = true,
  ["historique"] = true,
  ["coups_uci"] = true
}
local index_moteur
index_moteur = function(instance, cle)
  if champs_etat[cle] then
    return false
  end
  return bg_echecs[cle]
end
Pgn.nouveau_moteur = function(self)
  return setmetatable({
    joueur = false,
    historique = { },
    coups_uci = { },
    piece = false,
    depart = false,
    a_promouvoir = false,
    clics_piece = 0,
    prise_en_passant = false,
    message = "",
    sans_verification = false,
    roi = { },
    plateau = false
  }, {
    __index = index_moteur
  })
end
Pgn.appliquer = function(m, uci)
  local joueur_avant = m.joueur
  local ok, err = CoupsUci.appliquer(m, uci)
  if not (ok) then
    return false, err
  end
  if m.joueur == joueur_avant then
    return false, "coup sans effet : " .. tostring(uci)
  end
  return true, nil
end
local instantane
instantane = function(m)
  local hist = m.historique or { }
  local pep = nil
  if m.prise_en_passant and m.prise_en_passant.position then
    pep = {
      m.prise_en_passant.position[1],
      m.prise_en_passant.position[2]
    }
  end
  return {
    joueur = m.joueur,
    historique = (function()
      local _accum_0 = { }
      local _len_0 = 1
      for _index_0 = 1, #hist do
        local coup = hist[_index_0]
        do
          local _accum_1 = { }
          local _len_1 = 1
          for _index_1 = 1, #coup do
            local c = coup[_index_1]
            _accum_1[_len_1] = c
            _len_1 = _len_1 + 1
          end
          _accum_0[_len_0] = _accum_1
        end
        _len_0 = _len_0 + 1
      end
      return _accum_0
    end)(),
    coups_uci = (function()
      local _accum_0 = { }
      local _len_0 = 1
      local _list_0 = (m.coups_uci or { })
      for _index_0 = 1, #_list_0 do
        local c = _list_0[_index_0]
        _accum_0[_len_0] = c
        _len_0 = _len_0 + 1
      end
      return _accum_0
    end)(),
    a_promouvoir = m.a_promouvoir,
    pep = pep,
    plateau = (function()
      local _accum_0 = { }
      local _len_0 = 1
      for l in m:afficher():gmatch("[^\n]+") do
        _accum_0[_len_0] = l
        _len_0 = _len_0 + 1
      end
      return _accum_0
    end)()
  }
end
local restaurer
restaurer = function(m, s)
  do
    local _accum_0 = { }
    local _len_0 = 1
    local _list_0 = s.historique
    for _index_0 = 1, #_list_0 do
      local coup = _list_0[_index_0]
      do
        local _accum_1 = { }
        local _len_1 = 1
        for _index_1 = 1, #coup do
          local c = coup[_index_1]
          _accum_1[_len_1] = c
          _len_1 = _len_1 + 1
        end
        _accum_0[_len_0] = _accum_1
      end
      _len_0 = _len_0 + 1
    end
    m.historique = _accum_0
  end
  do
    local _accum_0 = { }
    local _len_0 = 1
    local _list_0 = s.coups_uci
    for _index_0 = 1, #_list_0 do
      local c = _list_0[_index_0]
      _accum_0[_len_0] = c
      _len_0 = _len_0 + 1
    end
    m.coups_uci = _accum_0
  end
  m:creer_plateau((function()
    local _accum_0 = { }
    local _len_0 = 1
    local _list_0 = s.plateau
    for _index_0 = 1, #_list_0 do
      local l = _list_0[_index_0]
      _accum_0[_len_0] = l
      _len_0 = _len_0 + 1
    end
    return _accum_0
  end)())
  m.joueur = s.joueur
  m.piece = false
  m.depart = false
  m.clics_piece = 0
  m.a_promouvoir = s.a_promouvoir or false
  m.prise_en_passant = false
  m.sans_verification = false
  if s.pep then
    local x, y
    do
      local _obj_0 = s.pep
      x, y = _obj_0[1], _obj_0[2]
    end
    m.prise_en_passant = m.plateau[y] and m.plateau[y][x]
  end
  m.message = ""
  return true
end
local legal
legal = function(m, uci)
  local s = instantane(m)
  local ok = Pgn.appliquer(m, uci)
  restaurer(m, s)
  return ok and true or false
end
local coups_pseudo
coups_pseudo = function(m)
  local liste = { }
  if not (m.plateau) then
    return liste
  end
  local sans = m.sans_verification
  for y = 1, #m.plateau do
    local _continue_0 = false
    repeat
      local ligne = m.plateau[y]
      if not (ligne) then
        _continue_0 = true
        break
      end
      for x = 1, #ligne do
        local _continue_1 = false
        repeat
          local p = ligne[x]
          if not (p and p.couleur == m.joueur) then
            _continue_1 = true
            break
          end
          for y2 = 1, #m.plateau do
            local _continue_2 = false
            repeat
              if not (m.plateau[y2]) then
                _continue_2 = true
                break
              end
              for x2 = 1, #m.plateau[y2] do
                local _continue_3 = false
                repeat
                  if not (m:verifier_coup({
                    x2,
                    y2
                  }, p, false, false, sans)) then
                    _continue_3 = true
                    break
                  end
                  local suffixe = ""
                  if p._let == "P" and (y2 == 1 or y2 == 8) then
                    suffixe = "q"
                  end
                  insert(liste, {
                    uci = tostring(CoupsUci.uci_depuis_case({
                      x,
                      y
                    })) .. tostring(CoupsUci.uci_depuis_case({
                      x2,
                      y2
                    })) .. tostring(suffixe),
                    x = x,
                    y = y,
                    x2 = x2,
                    y2 = y2
                  })
                  _continue_3 = true
                until true
                if not _continue_3 then
                  break
                end
              end
              _continue_2 = true
            until true
            if not _continue_2 then
              break
            end
          end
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
  return liste
end
Pgn.coups_legaux = function(m)
  local _accum_0 = { }
  local _len_0 = 1
  local _list_0 = coups_pseudo(m)
  for _index_0 = 1, #_list_0 do
    local c = _list_0[_index_0]
    if legal(m, c.uci) then
      _accum_0[_len_0] = c.uci
      _len_0 = _len_0 + 1
    end
  end
  return _accum_0
end
local est_prise
est_prise = function(m, piece, arrivee)
  if m.plateau[arrivee[2]][arrivee[1]] then
    return true
  end
  if not (piece._let == "P" and m.prise_en_passant and m.prise_en_passant ~= piece) then
    return false
  end
  local x, y
  do
    local _obj_0 = m.prise_en_passant.position
    x, y = _obj_0[1], _obj_0[2]
  end
  local pas = piece.couleur == blanc and -1 or 1
  return arrivee[1] == x and arrivee[2] == y + pas
end
local suffixe_echec
suffixe_echec = function(m)
  local roi = m.roi and m.roi[m.joueur]
  if not (roi) then
    return ""
  end
  if not (m:case_menacee(roi.position)) then
    return ""
  end
  local legaux = Pgn.coups_legaux(m)
  if #legaux > 0 then
    return "+"
  end
  return "#"
end
local cote_roque
cote_roque = function(m, piece, arrivee)
  if not (piece and piece.roi and piece.position) then
    return nil
  end
  local ok, prise, roque = m:verifier_coup(arrivee, piece, true, false, m.sans_verification)
  if not (ok and type(roque) == "table" and roque._let == "T") then
    return nil
  end
  return arrivee[1] > piece.position[1] and "h" or "a"
end
local decrire
decrire = function(m, uci, numero)
  if not (type(uci == "string" and #uci >= 4)) then
    return nil, "coup UCI invalide n°" .. tostring(numero) .. " : " .. tostring(tostring(uci))
  end
  local depart_nom, arrivee_nom = uci:sub(1, 2), uci:sub(3, 4)
  local promo = uci:sub(5, 5)
  local depart = CoupsUci.case_depuis_uci(depart_nom)
  local arrivee = CoupsUci.case_depuis_uci(arrivee_nom)
  if not (depart and arrivee) then
    return nil, "coup UCI invalide n°" .. tostring(numero) .. " : " .. tostring(uci)
  end
  local piece = m.plateau and m.plateau[depart[2]] and m.plateau[depart[2]][depart[1]]
  if not (piece) then
    return nil, "aucune pièce en " .. tostring(depart_nom) .. " n°" .. tostring(numero) .. " : " .. tostring(uci)
  end
  local nom = nil
  local cote = cote_roque(m, piece, arrivee)
  if cote then
    nom = cote == "h" and "O-O" or "O-O-O"
  else
    local milieu = ""
    local lettre = lettres[piece._let]
    if lettre ~= "" then
      local rivaux = { }
      local _list_0 = coups_pseudo(m)
      for _index_0 = 1, #_list_0 do
        local _continue_0 = false
        repeat
          local c = _list_0[_index_0]
          if not (c.uci:sub(3, 4) == arrivee_nom) then
            _continue_0 = true
            break
          end
          local p2 = m.plateau[c.y][c.x]
          if not (p2 and p2._let == piece._let and p2.couleur == piece.couleur) then
            _continue_0 = true
            break
          end
          if c.x == depart[1] and c.y == depart[2] then
            _continue_0 = true
            break
          end
          if not (legal(m, c.uci)) then
            _continue_0 = true
            break
          end
          insert(rivaux, c)
          _continue_0 = true
        until true
        if not _continue_0 then
          break
        end
      end
      if #rivaux > 0 then
        local colonne_unique, rangee_unique = true, true
        for _index_0 = 1, #rivaux do
          local c = rivaux[_index_0]
          if c.x == depart[1] then
            colonne_unique = false
          end
          if c.y == depart[2] then
            rangee_unique = false
          end
        end
        if colonne_unique then
          milieu = tostring(char(depart[1] + 96))
        elseif rangee_unique then
          milieu = tostring(9 - depart[2])
        else
          milieu = tostring(char(depart[1] + 96)) .. tostring(9 - depart[2])
        end
      end
    end
    local prise = est_prise(m, piece, arrivee)
    if prise and piece._let == "P" then
      milieu = tostring(char(depart[1] + 96))
    end
    nom = tostring(lettre) .. tostring(milieu) .. tostring(prise and 'x' or '') .. tostring(arrivee_nom)
    if promo ~= "" then
      nom = nom .. "=" .. tostring(promotions[promo])
    end
  end
  if not (Pgn.appliquer(m, uci)) then
    return nil, "coup illégal n°" .. tostring(numero) .. " : " .. tostring(uci)
  end
  nom = nom .. suffixe_echec(m)
  return nom
end
local connue
connue = function(cle)
  for _index_0 = 1, #ordre_entetes do
    local c = ordre_entetes[_index_0]
    if c == cle then
      return true
    end
  end
  return false
end
local echapper
echapper = function(valeur)
  valeur = valeur:gsub("\\", "\\\\")
  return valeur:gsub("\"", "\\\"")
end
local corps
corps = function(sans, resultat)
  local lignes = { }
  local courante, longueur = "", 0
  for i, san in ipairs(sans) do
    local prefixe = i % 2 == 1 and tostring(floor((i + 1) / 2)) .. ". " or ""
    local jeton = tostring(prefixe) .. tostring(san)
    local espacement = ""
    if #courante > 0 then
      espacement = " "
    end
    if #courante > 0 and longueur + 1 + #jeton > largeur - 1 then
      insert(lignes, courante)
      courante, longueur, espacement = "", 0, ""
    end
    courante = courante .. (espacement .. jeton)
    longueur = longueur + (#espacement + #jeton)
  end
  if #courante > 0 then
    courante = courante .. " "
  end
  courante = courante .. resultat
  insert(lignes, courante)
  return lignes
end
Pgn.exporter = function(coups, entetes, opts)
  if entetes == nil then
    entetes = { }
  end
  if not (type(coups == "table")) then
    return nil, "liste de coups invalide"
  end
  opts = opts or { }
  local m = Pgn.nouveau_moteur()
  if opts.fen then
    local ok, err = Fen.charger(m, opts.fen, opts)
    if not (ok) then
      return nil, err
    end
  elseif opts.chaine then
    local ok, err = m:commencer(opts.chaine)
    if not (ok) then
      return nil, err
    end
  else
    m:commencer()
  end
  local valeurs = { }
  local source = entetes or { }
  for cle, valeur in pairs(source) do
    valeurs[cle] = tostring(valeur)
  end
  if m.chess960 then
    valeurs.Variant = valeurs.Variant or "Chess960"
    valeurs.SetUp = valeurs.SetUp or "1"
    valeurs.FEN = valeurs.FEN or Fen.exporter(m)
  end
  local sans = { }
  for _index_0 = 1, #coups do
    local uci = coups[_index_0]
    local texte, err = decrire(m, uci, #sans + 1)
    if not (texte) then
      return nil, err
    end
    insert(sans, texte)
  end
  local ordre = { }
  for _index_0 = 1, #ordre_entetes do
    local cle = ordre_entetes[_index_0]
    if valeurs[cle] ~= nil then
      insert(ordre, cle)
    end
  end
  local noms
  do
    local _accum_0 = { }
    local _len_0 = 1
    for cle in pairs(valeurs) do
      _accum_0[_len_0] = cle
      _len_0 = _len_0 + 1
    end
    noms = _accum_0
  end
  sort(noms)
  for _index_0 = 1, #noms do
    local cle = noms[_index_0]
    if not (connue(cle)) then
      insert(ordre, cle)
    end
  end
  local resultat = valeurs.Result or "*"
  local entete = { }
  for _index_0 = 1, #ordre do
    local cle = ordre[_index_0]
    insert(entete, "[" .. tostring(cle) .. " \"" .. tostring(echapper(valeurs[cle])) .. "\"]")
  end
  local entete_texte = ""
  if #entete > 0 then
    entete_texte = (concat(entete, "\n")) .. "\n\n"
  end
  local lignes = corps(sans, resultat)
  local texte = entete_texte .. concat(lignes, "\n") .. "\n"
  return texte
end
local analyser
analyser = function(san)
  if san == "" then
    return nil, "coup SAN vide"
  end
  local echec = ""
  if san:match("%+$") then
    echec = "+"
  elseif san:match("#+$") then
    echec = "#"
  end
  local corps_san
  if echec == "" then
    corps_san = san
  else
    corps_san = san:sub(1, #san - 1)
  end
  if corps_san == "O-O" or corps_san == "0-0" then
    return {
      roque = 1,
      echec = echec,
      prise = false,
      promo = ""
    }
  end
  if corps_san == "O-O-O" or corps_san == "0-0-0" then
    return {
      roque = -1,
      echec = echec,
      prise = false,
      promo = ""
    }
  end
  local promo = ""
  if corps_san:match("=%a$") then
    promo = corps_san:match("(%a)$")
    corps_san = corps_san:sub(1, #corps_san - 2)
  end
  if #corps_san < 2 then
    return nil, "coup SAN trop court : " .. tostring(san)
  end
  local arrivee = corps_san:sub(-2)
  if not (arrivee:match("^[a-h][1-8]$")) then
    return nil, "case d'arrivée illisible : " .. tostring(san)
  end
  local tete = corps_san:sub(1, #corps_san - 2)
  local prise = false
  if #tete > 0 and (tete:sub(-1) == "x" or tete:sub(-1) == "X") then
    prise = true
    tete = tete:sub(1, #tete - 1)
  end
  local piece = nil
  if #tete > 0 then
    local c = tete:sub(1, 1)
    if lettres_inverses[c] then
      piece = c
      tete = tete:sub(2)
    end
  end
  local fichier, rangee = nil, nil
  if #tete > 0 then
    local c = tete:sub(#tete)
    if c >= "a" and c <= "h" then
      fichier = c
      tete = tete:sub(1, #tete - 1)
    end
  end
  if #tete > 0 then
    local c = tete:sub(#tete)
    if c >= "1" and c <= "8" then
      rangee = c
      tete = tete:sub(1, #tete - 1)
    end
  end
  if #tete > 0 then
    return nil, "coup SAN illisible : " .. tostring(san)
  end
  return {
    piece = piece,
    fichier = fichier,
    rangee = rangee,
    prise = prise,
    arrivee = arrivee,
    promo = promo,
    roque = nil,
    echec = echec
  }
end
local roque_uci
roque_uci = function(m, sens, numero)
  local roi = m.roi and m.roi[m.joueur]
  if not (roi and roi.position) then
    return nil, "coup illegal n°" .. tostring(numero) .. " : roque sans roi"
  end
  local kx, ky
  do
    local _obj_0 = roi.position
    kx, ky = _obj_0[1], _obj_0[2]
  end
  local sans = m.sans_verification
  for ax = 1, 8 do
    local _continue_0 = false
    repeat
      if ax == kx then
        _continue_0 = true
        break
      end
      if not ((ax > kx) == (sens > 0)) then
        _continue_0 = true
        break
      end
      local ok, prise, roque = m:verifier_coup({
        ax,
        ky
      }, roi, true, false, sans)
      if ok and type(roque) == "table" and roque._let == "T" and roque.couleur == roi.couleur then
        return tostring(CoupsUci.uci_depuis_case(roi.position)) .. tostring(CoupsUci.uci_depuis_case({
          ax,
          ky
        }))
      end
      _continue_0 = true
    until true
    if not _continue_0 then
      break
    end
  end
  return nil, "coup illegal n°" .. tostring(numero) .. " : roque impossible"
end
local resoudre
resoudre = function(m, san, numero)
  local d, err = analyser(san)
  if err then
    return nil, err
  end
  if d.roque then
    return roque_uci(m, d.roque, numero)
  end
  local trouves = { }
  local _list_0 = coups_pseudo(m)
  for _index_0 = 1, #_list_0 do
    local _continue_0 = false
    repeat
      local c = _list_0[_index_0]
      local depart_nom = c.uci:sub(1, 2)
      local p = m.plateau[c.y][c.x]
      if not (p) then
        _continue_0 = true
        break
      end
      if not (c.uci:sub(3, 4) == d.arrivee) then
        _continue_0 = true
        break
      end
      if d.piece then
        if not (lettres[p._let] == d.piece) then
          _continue_0 = true
          break
        end
      else
        if not (p._let == "P") then
          _continue_0 = true
          break
        end
      end
      if d.fichier then
        if not (depart_nom:sub(1, 1) == d.fichier) then
          _continue_0 = true
          break
        end
      end
      if d.rangee then
        if not (depart_nom:sub(2, 2) == d.rangee) then
          _continue_0 = true
          break
        end
      end
      if not (d.prise == est_prise(m, p, {
        c.x2,
        c.y2
      })) then
        _continue_0 = true
        break
      end
      if not ((c.uci:sub(5, 5) == "") == (d.promo == "")) then
        _continue_0 = true
        break
      end
      if d.promo then
        if not (c.uci:sub(5, 5) == d.promo:lower()) then
          _continue_0 = true
          break
        end
      end
      if legal(m, c.uci) then
        insert(trouves, c.uci)
      end
      _continue_0 = true
    until true
    if not _continue_0 then
      break
    end
  end
  if #trouves == 0 then
    return nil, "coup illégal n°" .. tostring(numero) .. " : " .. tostring(san)
  end
  if #trouves > 1 then
    return nil, "coup ambigu n°" .. tostring(numero) .. " : " .. tostring(san)
  end
  return trouves[1]
end
local lire_entetes
lire_entetes = function(texte)
  local entetes = { }
  local lignes
  do
    local _accum_0 = { }
    local _len_0 = 1
    for l in texte:gmatch("([^\n]*)\n") do
      _accum_0[_len_0] = l
      _len_0 = _len_0 + 1
    end
    lignes = _accum_0
  end
  local i = 1
  while i <= #lignes do
    local cle, valeur = lignes[i]:match("^%s*%[([^%s]+)%s+\"(.-)\"%s*%]%s*$")
    if not (cle) then
      break
    end
    valeur = valeur:gsub("\\\\\"", "\"")
    valeur = valeur:gsub("\\\\\\\\", "\\")
    entetes[cle] = valeur
    i = i + 1
  end
  local reste = concat((function()
    local _accum_0 = { }
    local _len_0 = 1
    for k = i, #lignes do
      _accum_0[_len_0] = lignes[k]
      _len_0 = _len_0 + 1
    end
    return _accum_0
  end)(), "\n")
  return entetes, reste
end
local nettoyer
nettoyer = function(texte)
  texte = texte:gsub("%b{}", " ")
  texte = texte:gsub(";[^\n]*", " ")
  texte = texte:gsub("%b()", " ")
  texte = texte:gsub("%s*[eE]%.%s*[pP]%.?", " ")
  texte = texte:gsub("%$%d+", " ")
  texte = texte:gsub("%d+%.%.%.", " ")
  texte = texte:gsub("%d+%.", " ")
  return texte:gsub("[!?]+", "")
end
local resultat_fini
resultat_fini = function(jeton)
  if jeton == "*" then
    return true
  end
  local motif = jeton:match("^%d+%-%d+$")
  if motif then
    return true
  end
  return (jeton:match("^%d+/%d+%-%d+/%d+$")) ~= nil
end
Pgn.importer = function(texte)
  if not (type(texte == "string")) then
    return nil, "texte PGN vide"
  end
  if not (texte:match("%S")) then
    return nil, "texte PGN vide"
  end
  local t = texte:gsub("\r\n", "\n")
  t = t:gsub("\r", "\n")
  if not (t:match("\n$")) then
    t = t .. "\n"
  end
  local entetes, reste = lire_entetes(t)
  reste = nettoyer(reste)
  local jetons
  do
    local _accum_0 = { }
    local _len_0 = 1
    for j in reste:gmatch("%S+") do
      _accum_0[_len_0] = j
      _len_0 = _len_0 + 1
    end
    jetons = _accum_0
  end
  local retenus = { }
  for i, j in ipairs(jetons) do
    local dernier = i == #jetons
    local est_resultat = dernier and (resultat_fini(j))
    if not (est_resultat) then
      insert(retenus, j)
    end
  end
  jetons = retenus
  local m = Pgn.nouveau_moteur()
  local fen = entetes.FEN
  local variante = entetes.Variant and entetes.Variant:lower() or ""
  local chess960 = nil
  if variante:match("960" or variante:match("fischer")) then
    chess960 = true
  end
  if type(fen) == "string" and fen:match("%S") then
    local ok, err = Fen.charger(m, fen, {
      chess960 = chess960
    })
    if not (ok) then
      return nil, "position de départ illisible : " .. tostring(err)
    end
  else
    m:commencer()
  end
  local coups = { }
  for _index_0 = 1, #jetons do
    local san = jetons[_index_0]
    local uci, err = resoudre(m, san, #coups + 1)
    if not (uci) then
      return nil, err
    end
    if not (Pgn.appliquer(m, uci)) then
      return nil, "coup illégal n°" .. tostring(#coups + 1) .. " : " .. tostring(san)
    end
    coups[#coups + 1] = uci
  end
  return {
    entetes = entetes,
    coups = coups,
    fen_depart = ((function()
      if type(fen) == "string" and fen:match("%S") then
        return fen
      else
        return nil
      end
    end)()),
    chaine_960 = m.chaine_960,
    chess960 = m.chess960 and true or false
  }
end
return Pgn
