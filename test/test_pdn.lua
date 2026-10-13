local helpers = require("test.helpers")
require("test.faux_koreader")
local BB = { }
BB.__index = BB
BB.Color8A = function(...)
  return {
    c = table.concat({
      ...,
      ","
    })
  }
end
BB.COLOR_BLACK = 0x000000
BB.COLOR_WHITE = 0xFFFFFF
BB.COLOR_GRAY_5 = 0x202020
BB.COLOR_GRAY_9 = 0xE0E0E0
BB.new = function(w, h)
  return setmetatable({
    w = w,
    h = h,
    blits = { },
    rects = { }
  }, BB)
end
BB.fill = function()
  return nil
end
BB.paintCircle = function()
  return nil
end
BB.paintRect = function(bb, x, y, w, h, c)
  bb.rects[#bb.rects + 1] = {
    x = x,
    y = y,
    w = w,
    h = h,
    c = c
  }
end
BB.alphablitFrom = function(so, s, x, y)
  so.blits[#so.blits + 1] = {
    sprite = s,
    x = x,
    y = y
  }
end
package.loaded["ffi/blitbuffer"] = BB
local Pdn = require("bg_pdn")
local CheckersModule = require("board_games_checkers")
local Notation = require("bg_notation")
local Checkers = require("bg_checkers")
local concat
concat = table.concat
local results = { }
local push
push = function(v)
  results[#results + 1] = v
end
local sombre
sombre = function(x, y)
  return (x + y) % 2 == 1
end
local case_de
case_de = function(n, taille)
  return Pdn.case(n, taille)
end
local mouvements_de
mouvements_de = function(texte)
  local i = texte:find("\n\n", 1, true)
  local corps
  if i then
    corps = texte:sub(i + 2)
  else
    corps = texte
  end
  local _accum_0 = { }
  local _len_0 = 1
  for m in corps:gmatch("%S+") do
    _accum_0[_len_0] = m
    _len_0 = _len_0 + 1
  end
  return _accum_0
end
local COUPS_OUVERTURE = {
  "d4 e5",
  "e7 f6",
  "h4 i5",
  "f6 d4",
  "c3 e5",
  "d8 e7"
}
local MOUVEMENTS_OUVERTURE = {
  "32-28",
  "18-23",
  "34-30",
  "23x32",
  "37x28",
  "12-18"
}
local PDN_OUVERTURE = concat({
  '[Event "Dames 10×10"]',
  '[Date "2026.10.13"]',
  '[White "Humain"]',
  '[Black "Machine"]',
  '[Result "*"]',
  '[GameType "20"]',
  "",
  "1. 32-28 18-23",
  "2. 34-30 23x32",
  "3. 37x28 12-18",
  ""
}, "\n")
local COUPS_CHECKERS = {
  "a3 b4",
  "b6 a5"
}
local MOUVEMENTS_CHECKERS = {
  "21-17",
  "9-13"
}
local COUPS_VOLANT = {
  "b4 a5",
  "a7 b6",
  "d4 c5",
  "b6 d4",
  "c3 e5",
  "b8 a7",
  "a5 b6",
  "a7 c5",
  "e5 d6",
  "c7 e5",
  "f4 d6 b4",
  "a9 b8",
  "b4 a5",
  "b10 a9",
  "a5 b6",
  "d8 c7",
  "b6 d8 b10",
  "d10 c9",
  "b10 d8 f6"
}
local MOUVEMENTS_VOLANT = {
  "31-26",
  "16-21",
  "32-27",
  "21x32",
  "37x28",
  "11-16",
  "26-21",
  "16x27",
  "28-22",
  "17x28",
  "33x22x31",
  "6-11",
  "31-26",
  "1-6",
  "26-21",
  "12-17",
  "21x12x1",
  "2-7",
  "1x12x23"
}
local MOUVEMENTS_AMBIGUS = concat({
  "1. 31-27 17-22",
  "2. 37-31 19-24",
  "3. 42-37 16-21",
  "4. 27x16 24-29",
  "5. 34x23 18x29",
  "6. 33x24 20x29",
  "7. 35-30 14-20",
  "8. 47-42 9-14",
  "9. 39-33 29-34",
  "10. 40x29 4-9",
  "11. 30-25 13-19",
  "12. 31-27 22x31",
  "13. 37x26 8-13",
  "14. 36-31 2-8",
  "15. 33-28 11-17",
  "16. 38-33 17-22",
  "17. 28x17 12x21",
  "18. 26x17 7-11",
  "19. 16x7 1x12x21",
  "20. 29-24"
}, "\n")
local COUPS_AMBIGUS = {
  "b4 c5",
  "c7 d6",
  "c3 b4",
  "g7 h6",
  "d2 c3",
  "a7 b6",
  "c5 a7",
  "h6 g5",
  "h4 f6",
  "e7 g5",
  "f4 h6",
  "i7 g5",
  "j4 i5",
  "h8 i7",
  "c1 d2",
  "g9 h8",
  "g3 f4",
  "g5 h4",
  "i3 g5",
  "h10 g9",
  "i5 j6",
  "f8 g7",
  "b4 c5",
  "d6 b4",
  "c3 a5",
  "e9 f8",
  "a3 b4",
  "d10 e9",
  "f4 e5",
  "b8 c7",
  "e3 f4",
  "c7 d6",
  "e5 c7",
  "d8 b6",
  "a5 c7",
  "c9 b8",
  "a7 c9",
  "b10 d8 b6",
  "g5 h6"
}
local partie_aleatoire
partie_aleatoire = function(taille, nb_coups, graine)
  math.randomseed(graine)
  local d = CheckersModule.def_dames(taille)
  d.nouvelle_partie_humaine()
  local joues = 0
  local garde = 0
  while joues < nb_coups and garde < 20000 do
    garde = garde + 1
    if d.est_finie() then
      break
    end
    local pos = d.position_ia()
    local coups = pos:coups()
    local n = #coups
    if n == 0 then
      break
    end
    local avant = #(d.coups())
    local clics = pos:vers_clics(coups[math.random(n)])
    local sx, sy
    do
      local _obj_0 = clics[1]
      sx, sy = _obj_0[1], _obj_0[2]
    end
    d.tap(sx, sy)
    for i = 2, #clics do
      local mx, my
      do
        local _obj_0 = clics[i]
        mx, my = _obj_0[1], _obj_0[2]
      end
      d.tap(mx, my)
    end
    if #(d.coups()) > avant then
      joues = joues + 1
    end
  end
  return d.coups()
end
push(helpers.runTest("numérotation PDN 10x10 : (2,1)=1, (1,2)=6, aller-retour sur les 50 cases", function()
  helpers.assertEqual(Pdn.numero(2, 1, 10), 1, "la case (2,1) vaut 1")
  helpers.assertEqual(Pdn.numero(1, 2, 10), 6, "la case (1,2) vaut 6")
  helpers.assertEqual(Pdn.numero(1, 1, 10), nil, "une case claire n'a pas de numéro")
  helpers.assertEqual(Pdn.numero(2, 2, 10), nil, "ni (2,2)")
  local vus = { }
  for y = 1, 10 do
    for x = 1, 10 do
      local _continue_0 = false
      repeat
        if not (sombre(x, y)) then
          _continue_0 = true
          break
        end
        local n = Pdn.numero(x, y, 10)
        helpers.assertTrue(n >= 1 and n <= 50, "numéro dans 1..50 (" .. tostring(n) .. ")")
        helpers.assertFalse(vus[n], "aucun numéro employé deux fois (" .. tostring(n) .. ")")
        vus[n] = true
        local bx, by = case_de(n, 10)
        helpers.assertEqual(tostring(bx) .. "," .. tostring(by), tostring(x) .. "," .. tostring(y), "aller-retour numéro -> case")
        local nx, ny = Notation.case(Notation.nom(x, y, 10, false), 10, 10, false)
        helpers.assertEqual(tostring(nx) .. "," .. tostring(ny), tostring(x) .. "," .. tostring(y), "le nom de la case redonne la même case")
        _continue_0 = true
      until true
      if not _continue_0 then
        break
      end
    end
  end
  for n = 51, 60 do
    local bx = case_de(n, 10)
    helpers.assertFalse(bx, tostring(n) .. " : hors plateau 10x10")
  end
end))
push(helpers.runTest("numérotation PDN 8x8 : 32 cases, 1..12 aux noirs et 21..32 aux blancs", function()
  helpers.assertEqual(Pdn.numero(2, 1, 8), 1, "la case (2,1) vaut 1")
  helpers.assertEqual(Pdn.numero(1, 2, 8), 5, "la case (1,2) vaut 5")
  local vus = { }
  for y = 1, 8 do
    for x = 1, 8 do
      local _continue_0 = false
      repeat
        if not (sombre(x, y)) then
          _continue_0 = true
          break
        end
        local n = Pdn.numero(x, y, 8)
        helpers.assertTrue(n >= 1 and n <= 32, "numéro dans 1..32 (" .. tostring(n) .. ")")
        helpers.assertFalse(vus[n], "aucun numéro employé deux fois (" .. tostring(n) .. ")")
        vus[n] = true
        local bx, by = case_de(n, 8)
        helpers.assertEqual(tostring(bx) .. "," .. tostring(by), tostring(x) .. "," .. tostring(y), "aller-retour numéro -> case")
        _continue_0 = true
      until true
      if not _continue_0 then
        break
      end
    end
  end
  local m = Checkers({
    board_size = 8
  })
  m:reset()
  for y = 1, 8 do
    for x = 1, 8 do
      local _continue_0 = false
      repeat
        local p = m:get_piece(x, y)
        if not (p) then
          _continue_0 = true
          break
        end
        local n = Pdn.numero(x, y, 8)
        if p:is_white() then
          helpers.assertTrue(n >= 21 and n <= 32, "un blanc porte un numéro 21..32 (" .. tostring(n) .. ")")
        else
          helpers.assertTrue(n >= 1 and n <= 12, "un noir porte un numéro 1..12 (" .. tostring(n) .. ")")
        end
        _continue_0 = true
      until true
      if not _continue_0 then
        break
      end
    end
  end
end))
push(helpers.runTest("ouverture 10x10 : export exactement attendu, réimport identique", function()
  local texte, err = Pdn.exporter(COUPS_OUVERTURE, 10, {
    Event = "Dames 10×10",
    Date = "2026.10.13",
    White = "Humain",
    Black = "Machine",
    Result = "*"
  })
  helpers.assertFalse(err, "pas d'erreur à l'export")
  helpers.assertEqual(texte, PDN_OUVERTURE, "texte PDN de l'ouverture")
  local r
  r, err = Pdn.importer(PDN_OUVERTURE, 10)
  helpers.assertFalse(err, "pas d'erreur à l'import")
  helpers.assertEqual(concat(r.coups, "|"), concat(COUPS_OUVERTURE, "|"), "mêmes coups bruts")
  helpers.assertEqual(r.entetes.Event, "Dames 10×10", "en-tête Event relu")
  helpers.assertEqual(r.entetes.White, "Humain", "en-tête White relu")
  return helpers.assertEqual(r.entetes["GameType"], "20", "en-tête GameType relu")
end))
push(helpers.runTest("ouverture 8x8 : 21-17 9-13, GameType 21", function()
  local texte, err = Pdn.exporter(COUPS_CHECKERS, 8, {
    Event = "Checkers",
    White = "Humain",
    Black = "Humain",
    Result = "*"
  })
  helpers.assertFalse(err, "pas d'erreur à l'export")
  helpers.assertTrue(texte:match('%[GameType "21"%]'), "GameType 21 en tête")
  local mvt = mouvements_de(texte)
  helpers.assertEqual(concat(mvt, " "), "1. 21-17 9-13", "mouvements exportés")
  local r
  r, err = Pdn.importer(texte, 8)
  helpers.assertFalse(err, "pas d'erreur à l'import")
  return helpers.assertEqual(concat(r.coups, "|"), concat(COUPS_CHECKERS, "|"), "mêmes coups bruts")
end))
push(helpers.runTest("un résultat terminé est écrit en fin de texte des coups", function()
  local texte = Pdn.exporter(COUPS_OUVERTURE, 10, {
    Event = "Finie",
    Result = "1-0"
  })
  local mvt = mouvements_de(texte)
  helpers.assertEqual(mvt[#mvt], "1-0", "le résultat clôt le texte")
  local r = Pdn.importer(texte, 10)
  helpers.assertEqual(concat(r.coups, "|"), concat(COUPS_OUVERTURE, "|"), "les coups restent lus")
  return helpers.assertEqual(r.entetes.Result, "1-0", "résultat relu")
end))
push(helpers.runTest("rafle et dame volante 10x10 : export attendu, réimport à l'identique", function()
  local texte, err = Pdn.exporter(COUPS_VOLANT, 10, {
    Event = "Volante"
  })
  helpers.assertFalse(err, "pas d'erreur à l'export")
  local m = mouvements_de(texte)
  local sans_numeros
  do
    local _accum_0 = { }
    local _len_0 = 1
    for _index_0 = 1, #m do
      local c = m[_index_0]
      if not c:match("^%d+%.$") then
        _accum_0[_len_0] = c
        _len_0 = _len_0 + 1
      end
    end
    sans_numeros = _accum_0
  end
  helpers.assertEqual(concat(sans_numeros, " "), concat(MOUVEMENTS_VOLANT, " "), "les 19 coups exportés")
  local r
  r, err = Pdn.importer(texte, 10)
  helpers.assertFalse(err, "pas d'erreur à l'import")
  return helpers.assertEqual(concat(r.coups, "|"), concat(COUPS_VOLANT, "|"), "rejeu identique coup par coup")
end))
push(helpers.runTest("la dame volante du 19e coup glisse au-delà d'une case vide", function()
  local texte = Pdn.exporter(COUPS_VOLANT, 10, { })
  local m = mouvements_de(texte)
  helpers.assertEqual(m[#m], "1x12x23", "le dernier coup est la rafle volante 1x12x23")
  local r = Pdn.importer(texte, 10)
  helpers.assertEqual(r.coups[#r.coups], "b10 d8 f6", "import du coup volant")
  local dixhuit
  do
    local _accum_0 = { }
    local _len_0 = 1
    for i = 1, 18 do
      _accum_0[_len_0] = COUPS_VOLANT[i]
      _len_0 = _len_0 + 1
    end
    dixhuit = _accum_0
  end
  local sans_volant = (texte:gsub("%s+1x12x23%s*$", ""))
  local complet = sans_volant .. " 20. 1x23"
  local r2, err = Pdn.importer(complet, 10)
  helpers.assertFalse(err, "la forme abrégée 1x23 est acceptée")
  helpers.assertEqual(r2.coups[#r2.coups], "b10 d8 f6", "et désigne la même rafle volante")
  local debut_r2
  do
    local _accum_0 = { }
    local _len_0 = 1
    for i = 1, 18 do
      _accum_0[_len_0] = r2.coups[i]
      _len_0 = _len_0 + 1
    end
    debut_r2 = _accum_0
  end
  return helpers.assertEqual(concat(dixhuit, "|"), concat(debut_r2, "|"), "les dix-huit coups précédents sont inchangés")
end))
push(helpers.runTest("ambiguïté d'une rafle (même départ, même arrivée) : premier coup légal", function()
  local r, err = Pdn.importer(MOUVEMENTS_AMBIGUS, 10)
  helpers.assertFalse(err, "pas d'erreur sur la position ambiguë")
  helpers.assertEqual(concat(r.coups, "|"), concat(COUPS_AMBIGUS, "|"), "les 39 coups sont relus")
  local essai = MOUVEMENTS_AMBIGUS .. "\n21. 20x38"
  local court
  court, err = Pdn.importer(essai, 10)
  helpers.assertFalse(err, "la forme abrégée ne lève aucune exception")
  helpers.assertEqual(court.coups[#court.coups], "i7 g5 e3 c1 a3 c5 e3", "premier coup légal")
  essai = MOUVEMENTS_AMBIGUS .. "\n21. 20x29x38x27x36x47x38"
  local complet
  complet, err = Pdn.importer(essai, 10)
  helpers.assertFalse(err, "la chaîne complète est acceptée")
  helpers.assertEqual(complet.coups[#complet.coups], "i7 g5 e3 c5 a3 c1 e3", "c'est la deuxième chaîne")
  essai = MOUVEMENTS_AMBIGUS .. "\n21. 20x29x38x47x36x27x38"
  local autre
  autre, err = Pdn.importer(essai, 10)
  helpers.assertFalse(err, "l'autre chaîne est acceptée")
  return helpers.assertEqual(autre.coups[#autre.coups], "i7 g5 e3 c1 a3 c5 e3", "et rend le premier coup légal")
end))
push(helpers.runTest("fichier réel : CRLF, commentaires, variantes, NAG, en-têtes inconnus", function()
  local brut = concat({
    '[Event "Dames 10×10"]',
    '[Site "Paris"]',
    '[Unknown "peu importe"]',
    '[GameType "20"]',
    "",
    "1. 32-28 {le gambit du roi} 18-23 ; coup joué",
    "2. 34-30 (variante 34-29) 23x32 $1",
    "3. 37x28 12-18",
    "4-5. *"
  }, "\r\n")
  local r, err = Pdn.importer(brut, 10)
  helpers.assertFalse(err, "pas d'erreur : " .. tostring(err))
  helpers.assertEqual(concat(r.coups, "|"), concat(COUPS_OUVERTURE, "|"), "les six coups malgré les fioritures")
  helpers.assertEqual(r.entetes.Site, "Paris", "en-tête Site relu")
  return helpers.assertEqual(r.entetes.Unknown, "peu importe", "en-tête inconnu conservé")
end))
push(helpers.runTest("coup illégal : refus avec un message lisible, jamais d'exception", function()
  local r, err = Pdn.importer("1. 32-28 18-23 2. 99-88", 10)
  helpers.assertFalse(r, "aucune partie rendue")
  local trouve = tostring(err)
  trouve = trouve:match("illégal")
  helpers.assertTrue(err and trouve, "message lisible (" .. tostring(err) .. ")")
  r, err = Pdn.importer("1. 32-28 18-23 2. 32-28", 10)
  helpers.assertFalse(r, "un coup déjà joué est refusé")
  r, err = Pdn.importer("1. 32-28 18-23 2. 34x30", 10)
  helpers.assertFalse(r, "une prise là où il n'y a rien à prendre est refusée")
  r, err = Pdn.importer("1. 32-28 18-23 2. bidon", 10)
  helpers.assertFalse(r, "un jeton incompréhensible est refusé")
  trouve = tostring(err)
  trouve = trouve:match("illisible")
  helpers.assertTrue(err and trouve, "message lisible (" .. tostring(err) .. ")")
  r, err = Pdn.importer("", 10)
  helpers.assertFalse(r, "un fichier vide est refusé")
  local texte
  texte, err = Pdn.exporter({
    "d4 e5",
    "h4 i5"
  }, 10, { })
  helpers.assertFalse(texte, "l'export refuse aussi un coup illégal")
  trouve = tostring(err)
  trouve = trouve:match("illégal")
  return helpers.assertTrue(err and trouve, "message d'export lisible (" .. tostring(err) .. ")")
end))
push(helpers.runTest("20 parties aléatoires : aller-retour PDN sur les deux tailles", function()
  local _list_0 = {
    8,
    10
  }
  for _index_0 = 1, #_list_0 do
    local taille = _list_0[_index_0]
    local prises = 0
    for i = 1, 20 do
      local graine = 30000 + 100 * taille + i
      local bruts = partie_aleatoire(taille, 40, graine)
      helpers.assertTrue(#bruts >= 30, "partie jouée (" .. tostring(taille) .. ", " .. tostring(#bruts) .. " coups)")
      local entetes = {
        Event = "aléatoire",
        White = "Humain",
        Black = "Machine",
        Result = "*"
      }
      local texte, err = Pdn.exporter(bruts, taille, entetes)
      helpers.assertFalse(err, "export sans erreur (" .. tostring(taille) .. ", " .. tostring(i) .. ")")
      for mot in texte:gmatch("%S+") do
        if mot:match("%d+x") then
          prises = prises + 1
        end
      end
      local r
      r, err = Pdn.importer(texte, taille)
      helpers.assertFalse(err, "import sans erreur (" .. tostring(taille) .. ", " .. tostring(i) .. ") : " .. tostring(err))
      helpers.assertEqual(concat(r.coups, "|"), concat(bruts, "|"), "aller-retour identique (" .. tostring(taille) .. ", " .. tostring(i) .. ")")
    end
    helpers.assertTrue(prises > 0, "des prises exportées et réimportées (" .. tostring(taille) .. ")")
  end
end))
push(helpers.runTest("def : formats_echange et conversion PDN des deux variantes", function()
  local variantes = {
    {
      10,
      "dames",
      COUPS_OUVERTURE,
      MOUVEMENTS_OUVERTURE
    },
    {
      8,
      "checkers",
      COUPS_CHECKERS,
      MOUVEMENTS_CHECKERS
    }
  }
  for v = 1, #variantes do
    local taille, cle, coups, mouvements
    do
      local _obj_0 = variantes[v]
      taille, cle, coups, mouvements = _obj_0[1], _obj_0[2], _obj_0[3], _obj_0[4]
    end
    local d = CheckersModule.def_dames(taille)
    local fmts = d.formats_echange()
    helpers.assertEqual(#fmts, 1, "un seul format d'échange (" .. tostring(taille) .. ")")
    helpers.assertEqual(fmts[1].id, "pdn", "identifiant pdn (" .. tostring(taille) .. ")")
    helpers.assertEqual(fmts[1].extension, "pdn", "extension pdn (" .. tostring(taille) .. ")")
    helpers.assertTrue(fmts[1].libelle, "un libellé (" .. tostring(taille) .. ")")
    d.nouvelle_partie_humaine()
    helpers.assertTrue(d.rejouer(coups), "partie rejouée (" .. tostring(taille) .. ")")
    local avant = d.exporter()
    local partie = {
      jeu = cle,
      date = "2026.10.13",
      blancs = "Humain",
      noirs = "Machine",
      resultat = "*",
      coups = d.coups()
    }
    local texte, err = d.convertir_export("pdn", partie)
    helpers.assertFalse(err, "pas d'erreur à l'export du def (" .. tostring(taille) .. ")")
    helpers.assertTrue(texte:match("^%[Event"), "texte PDN (" .. tostring(taille) .. ")")
    local attendu
    if taille == 10 then
      attendu = '%[GameType "20"%]'
    else
      attendu = '%[GameType "21"%]'
    end
    helpers.assertTrue(texte:match(attendu), "bon GameType (" .. tostring(taille) .. ")")
    local mvt = mouvements_de(texte)
    local sans_num
    do
      local _accum_0 = { }
      local _len_0 = 1
      for _index_0 = 1, #mvt do
        local c = mvt[_index_0]
        if not c:match("^%d+%.$") then
          _accum_0[_len_0] = c
          _len_0 = _len_0 + 1
        end
      end
      sans_num = _accum_0
    end
    helpers.assertEqual(concat(sans_num, " "), concat(mouvements, " "), "mouvements exportés (" .. tostring(taille) .. ")")
    helpers.assertEqual(d.exporter(), avant, "l'export n'a pas touché la partie en cours (" .. tostring(taille) .. ")")
    local importee
    importee, err = d.convertir_import("pdn", texte)
    helpers.assertFalse(err, "pas d'erreur à l'import du def (" .. tostring(taille) .. ")")
    helpers.assertEqual(concat(importee.coups, "|"), concat(coups, "|"), "mêmes coups (" .. tostring(taille) .. ")")
    helpers.assertEqual(importee.jeu, cle, "jeu de la partie importée (" .. tostring(taille) .. ")")
    helpers.assertEqual(d.exporter(), avant, "l'import n'a pas touché la partie en cours (" .. tostring(taille) .. ")")
    helpers.assertEqual(concat(d.coups(), "|"), concat(coups, "|"), "journal intact (" .. tostring(taille) .. ")")
    texte, err = d.convertir_export("pgn", { })
    helpers.assertFalse(texte, "un format inconnu est refusé (" .. tostring(taille) .. ")")
    helpers.assertTrue(err, "avec un message (" .. tostring(taille) .. ")")
  end
end))
if not helpers.report(results) then
  os.exit(1)
end
return print("All tests passed")
