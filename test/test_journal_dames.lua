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
local CheckersModule = require("board_games_checkers")
local Notation = require("bg_notation")
local concat
concat = table.concat
local floor
floor = math.floor
local results = { }
local push
push = function(v)
  results[#results + 1] = v
end
local U = 100
local RAYON = floor(U * 0.4)
local coin_piece
coin_piece = function(c, r)
  return floor((c - 1) * U + U / 2) - (RAYON + 1), floor((r - 1) * U + U / 2) - (RAYON + 1)
end
local blits_de
blits_de = function(bb, autres)
  local liste = { }
  local _list_0 = bb.blits
  for _index_0 = 1, #_list_0 do
    local b = _list_0[_index_0]
    local absent = true
    for _index_1 = 1, #autres do
      local a = autres[_index_1]
      if a.x == b.x and a.y == b.y then
        absent = false
      end
    end
    if absent then
      liste[#liste + 1] = b
    end
  end
  return liste
end
local nom
nom = function(x, y)
  return Notation.nom(x, y, 8, false)
end
local tri
tri = function(liste)
  local t = { }
  for _index_0 = 1, #liste do
    local b = liste[_index_0]
    t[#t + 1] = tostring(b.x) .. "," .. tostring(b.y)
  end
  table.sort(t)
  return t
end
local position_rafle
position_rafle = function(trait)
  return concat({
    "8",
    "00000000",
    "00002000",
    "00000000",
    "00200000",
    "01000000",
    "00000000",
    "00000000",
    "00000000",
    trait,
    "",
    "0",
    "",
    "",
    "",
    "",
    ""
  }, "\n")
end
push(helpers.runTest("un pas simple blanc puis un noir : deux coups a deux cases", function()
  local d = CheckersModule.def_dames(8)
  d.nouvelle_partie_humaine()
  helpers.assertEqual(#(d.coups()), 0, "journal vide au depart")
  helpers.assertEqual(d.noter_dernier(), nil, "aucun dernier coup au depart")
  helpers.assertFalse(d.tap(1, 6), "la selection seule n'ecrit rien")
  helpers.assertEqual(#(d.coups()), 0, "la selection n'ecrit rien")
  helpers.assertTrue(d.tap(2, 5), "coup joue")
  local c = d.coups()
  helpers.assertEqual(#c, 1, "un coup joue")
  helpers.assertEqual(c[1], tostring(Notation.nom(1, 6, 8, false)) .. " " .. tostring(Notation.nom(2, 5, 8, false)))
  helpers.assertEqual(d.noter_dernier(), "Dernier coup : blancs " .. tostring(c[1]:gsub(' ', '-')))
  helpers.assertFalse(d.tap(2, 3), "selection noire")
  helpers.assertTrue(d.tap(1, 4), "coup noir joue")
  c = d.coups()
  helpers.assertEqual(#c, 2, "deux coups joues")
  helpers.assertEqual(c[2], tostring(Notation.nom(2, 3, 8, false)) .. " " .. tostring(Notation.nom(1, 4, 8, false)))
  return helpers.assertEqual(d.noter_dernier(), "Dernier coup : noirs " .. tostring(c[2]:gsub(' ', '-')))
end))
push(helpers.runTest("une rafle de deux prises est UN seul coup a trois cases", function()
  local d = CheckersModule.def_dames(8)
  helpers.assertTrue(d.importer(position_rafle(1)), "position importee")
  d.tap(2, 5)
  helpers.assertEqual(#(d.coups()), 0, "rien pendant la rafle")
  helpers.assertTrue(d.tap(4, 3), "premiere prise")
  helpers.assertEqual(#(d.coups()), 0, "toujours rien : la rafle n'est pas finie")
  helpers.assertTrue(d.tap(6, 1), "seconde prise : la rafle est finie")
  local c = d.coups()
  helpers.assertEqual(#c, 1, "un seul coup pour toute la rafle")
  local cases = {
    nom(2, 5)
  }
  cases[#cases + 1] = nom(4, 3)
  cases[#cases + 1] = nom(6, 1)
  local attendu = concat(cases, " ")
  helpers.assertEqual(c[1], attendu, "les trois cases du coup, depart compris")
  return helpers.assertEqual(d.noter_dernier(), "Dernier coup : blancs " .. tostring(attendu:gsub(' ', '-')))
end))
push(helpers.runTest("sauvegarde/rechargement en pleine rafle : parcours conserve, coup non duplique", function()
  local d = CheckersModule.def_dames(8)
  helpers.assertTrue(d.importer(position_rafle(1)), "position importee")
  d.tap(2, 5)
  helpers.assertTrue(d.tap(4, 3), "premiere prise")
  local milieu = d.exporter()
  local d2 = CheckersModule.def_dames(8)
  helpers.assertTrue(d2.importer(milieu), "rechargement en pleine rafle")
  helpers.assertEqual(#(d2.coups()), 0, "aucun coup enregistre avant la fin")
  local pieces = d2.texte_statut()
  local trouvee = false
  for _index_0 = 1, #pieces do
    local l = pieces[_index_0]
    if l:match("Prise multiple") then
      trouvee = true
    end
  end
  helpers.assertTrue(trouvee, "le parcours en cours est conserve (piece active)")
  helpers.assertTrue(d2.tap(6, 1), "la rafle peut etre achevee apres rechargement")
  local c = d2.coups()
  helpers.assertEqual(#c, 1, "le coup acheve est enregistre une seule fois")
  local cases = {
    nom(2, 5)
  }
  cases[#cases + 1] = nom(4, 3)
  cases[#cases + 1] = nom(6, 1)
  helpers.assertEqual(c[1], concat(cases, " "))
  helpers.assertTrue(d.tap(6, 1), "la rafle d'origine est achevee elle aussi")
  return helpers.assertEqual(d2.exporter(), d.exporter(), "etats identiques apres rejeu du coup")
end))
push(helpers.runTest("annulation (import d'un export anterieur) : journal identique a avant", function()
  local d = CheckersModule.def_dames(8)
  d.nouvelle_partie_humaine()
  d.tap(1, 6)
  d.tap(2, 5)
  local avant = d.exporter()
  local coup_avant = d.coups()
  d.tap(2, 3)
  d.tap(1, 4)
  helpers.assertEqual(#(d.coups()), 2, "deux coups de plus")
  helpers.assertTrue(d.importer(avant), "retour a l'instantane")
  helpers.assertEqual(table.concat(d.coups(), "|"), table.concat(coup_avant, "|"), "journal exactement restaure")
  return helpers.assertEqual(d.exporter(), avant, "etat exactement restaure")
end))
local partie_aleatoire
partie_aleatoire = function(taille, nb_coups)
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
  return d, joues
end
push(helpers.runTest("rejouer! (coups!) redonne exactement l'export (8x8)", function()
  math.randomseed(20261013)
  local d, joues = partie_aleatoire(8, 40)
  helpers.assertTrue(joues >= 30, "partie jouee jusqu'au bout (" .. tostring(joues) .. " coups)")
  local attendu = d.exporter()
  local d2 = CheckersModule.def_dames(8)
  local liste = d.coups()
  helpers.assertTrue(d2.rejouer(liste, "rejeu accepte"))
  helpers.assertEqual(#(d2.coups()), #(d.coups()), " meme nombre de coups")
  helpers.assertEqual(table.concat(d2.coups(), "|"), table.concat(d.coups(), "|"), "memes coups")
  return helpers.assertEqual(d2.exporter(), attendu, "etat identique")
end))
push(helpers.runTest("rejouer! (coups!) redonne exactement l'export (10x10)", function()
  math.randomseed(4242)
  local d, joues = partie_aleatoire(10, 40)
  helpers.assertTrue(joues >= 30, "partie jouee jusqu'au bout (" .. tostring(joues) .. " coups)")
  local attendu = d.exporter()
  local d2 = CheckersModule.def_dames(10)
  local liste = d.coups()
  helpers.assertTrue(d2.rejouer(liste, "rejeu accepte"))
  helpers.assertEqual(table.concat(d2.coups(), "|"), table.concat(d.coups(), "|"), "memes coups")
  return helpers.assertEqual(d2.exporter(), attendu, "etat identique")
end))
push(helpers.runTest("rejouer! refuse un coup illegal", function()
  local d = CheckersModule.def_dames(8)
  helpers.assertFalse(d.rejouer({
    "a1 b2"
  }, "coup illegal -> faux"))
  helpers.assertFalse(d.rejouer({
    ""
  }, "coup vide -> faux"))
  helpers.assertFalse(d.rejouer({
    "a1"
  }, "une seule case -> faux"))
  helpers.assertFalse(d.rejouer({
    "z9 b2"
  }, "nom hors plateau -> faux"))
  return helpers.assertTrue(d.rejouer({ }, "liste vide -> vrai"))
end))
push(helpers.runTest("orientation : vrai seulement pour la machine en couleur noire", function()
  local _list_0 = {
    8,
    10
  }
  for _index_0 = 1, #_list_0 do
    local taille = _list_0[_index_0]
    local d = CheckersModule.def_dames(taille)
    helpers.assertTrue(d.orientation({
      machine = true,
      joueur = 2
    }), "machine, noirs : retourne")
    helpers.assertFalse(d.orientation({
      machine = false,
      joueur = 2
    }), "deux joueurs, noirs : droit")
    helpers.assertFalse(d.orientation({
      machine = true,
      joueur = 1
    }), "machine, blancs : droit")
    helpers.assertFalse(d.orientation({ }), "config absente : droit")
  end
end))
push(helpers.runTest("dessiner retourne : les pieces tournent de 180 degres", function()
  local d = CheckersModule.def_dames(10)
  d.nouvelle_partie_humaine()
  local bb = BB.new(1000, 1000)
  d.dessiner(bb, U, {
    nuit = false,
    orientation = true,
    u = U,
    aide = false
  })
  local xa, ya = coin_piece(9, 10)
  local present = false
  local _list_0 = bb.blits
  for _index_0 = 1, #_list_0 do
    local b = _list_0[_index_0]
    if b.x == xa and b.y == ya then
      present = true
    end
  end
  helpers.assertTrue(present, "blit en (" .. tostring(xa) .. "," .. tostring(ya) .. ") : " .. tostring(#bb.blits) .. " blits, premier " .. tostring(bb.blits[1].x) .. "," .. tostring(bb.blits[1].y))
  local bb2 = BB.new(1000, 1000)
  d.dessiner(bb2, U, {
    nuit = false,
    orientation = false,
    u = U,
    aide = false
  })
  local xm, ym = coin_piece(2, 1)
  local present2 = false
  local _list_1 = bb2.blits
  for _index_0 = 1, #_list_1 do
    local b = _list_1[_index_0]
    if b.x == xm and b.y == ym then
      present2 = true
    end
  end
  helpers.assertTrue(present2, "sans rotation, blit en (" .. tostring(xm) .. "," .. tostring(ym) .. ")")
  local pivote = { }
  local _list_2 = bb2.blits
  for _index_0 = 1, #_list_2 do
    local b = _list_2[_index_0]
    local c = math.floor(b.x + (RAYON + 1) - U / 2) / U + 1
    local r = math.floor(b.y + (RAYON + 1) - U / 2) / U + 1
    local pc, pr = Notation.pivoter(c, r, 10, 10)
    local px, py = coin_piece(pc, pr)
    pivote[#pivote + 1] = {
      x = px,
      y = py
    }
  end
  helpers.assertEqual(table.concat(tri(pivote, " ")), table.concat(tri(bb2.blits, " ")), "le contenu est bien une rotation")
  local sombres = 0
  local _list_3 = bb.rects
  for _index_0 = 1, #_list_3 do
    local r = _list_3[_index_0]
    if r.c == BB.COLOR_GRAY_9 then
      sombres = sombres + 1
    end
  end
  helpers.assertEqual(sombres, 50, "le damier garde ses 50 cases sombres")
  local bb3 = BB.new(1000, 1000)
  d.dessiner(bb3, U, {
    nuit = true,
    orientation = true,
    u = U,
    aide = false
  })
  local sombres_nuit = 0
  local _list_4 = bb3.rects
  for _index_0 = 1, #_list_4 do
    local r = _list_4[_index_0]
    if r.c == BB.COLOR_GRAY_5 then
      sombres_nuit = sombres_nuit + 1
    end
  end
  return helpers.assertEqual(sombres_nuit, 50, "damier de nuit : 50 cases sombres")
end))
push(helpers.runTest("les points de coup (aide) suivent la rotation", function()
  local d = CheckersModule.def_dames(10)
  d.nouvelle_partie_humaine()
  d.tap(2, 7)
  local attendus = { }
  local pos = d.position_ia()
  local _list_0 = pos:coups()
  for _index_0 = 1, #_list_0 do
    local _continue_0 = false
    repeat
      local c = _list_0[_index_0]
      if not (c.depart[1] == 2 and c.depart[2] == 7) then
        _continue_0 = true
        break
      end
      local _list_1 = c.chemin
      for _index_1 = 1, #_list_1 do
        local p = _list_1[_index_1]
        local cx, cy = Notation.pivoter(p[1], p[2], 10, 10)
        attendus[#attendus + 1] = {
          x = floor((cx - 1) * U + U / 2),
          y = floor((cy - 1) * U + U / 2)
        }
      end
      _continue_0 = true
    until true
    if not _continue_0 then
      break
    end
  end
  helpers.assertTrue(#attendus > 0, "des destinations existent")
  local hr = floor(U / 6)
  local bb = BB.new(1000, 1000)
  d.dessiner(bb, U, {
    nuit = false,
    orientation = true,
    u = U,
    aide = true
  })
  local bb2 = BB.new(1000, 1000)
  d.dessiner(bb2, U, {
    nuit = false,
    orientation = true,
    u = U,
    aide = false
  })
  local points = blits_de(bb, bb2.blits)
  local vus = { }
  for _index_0 = 1, #points do
    local b = points[_index_0]
    vus[#vus + 1] = {
      x = b.x + (hr + 1),
      y = b.y + (hr + 1)
    }
  end
  helpers.assertEqual(#vus, #attendus, "un point par destination (" .. tostring(#vus) .. " vs " .. tostring(#attendus) .. ")")
  for _index_0 = 1, #attendus do
    local a = attendus[_index_0]
    local trouve = false
    for _index_1 = 1, #vus do
      local v = vus[_index_1]
      if v.x == a.x and v.y == a.y then
        trouve = true
      end
    end
    helpers.assertTrue(trouve, "point attendu en (" .. tostring(a.x) .. "," .. tostring(a.y) .. ")")
  end
end))
push(helpers.runTest("aucune migration : l'ancien checkers_game.sav est ignore", function()
  os.execute("mkdir -p ./tests/tmp")
  os.execute("rm -f ./tests/tmp/checkers.sav ./tests/tmp/checkers_game.sav")
  local ancien = concat({
    "8",
    "00000000",
    "00000000",
    "00000000",
    "00000000",
    "00000000",
    "00000000",
    "00000000",
    "00000000",
    "2",
    "",
    "1",
    "0",
    "",
    "",
    ""
  }, "\n")
  local f = io.open("./tests/tmp/checkers_game.sav", "w")
  f:write(ancien)
  f:close()
  local d = CheckersModule.def_dames(8)
  d.charger_sauvegarde()
  helpers.assertEqual(d.joueur_au_trait(), 1, "la partie n'est pas reprise")
  helpers.assertFalse(d.est_finie(), "et n'est pas declaree finie non plus")
  local cree = io.open("./tests/tmp/checkers.sav", "r")
  helpers.assertFalse(cree, "aucun checkers.sav cree par migration")
  if cree then
    cree:close()
  end
  return os.execute("rm -f ./tests/tmp/checkers_game.sav")
end))
local position_finie
position_finie = function(taille, gagnant)
  local lignes = {
    tostring(taille)
  }
  for _ = 1, taille do
    lignes[#lignes + 1] = string.rep("0", taille)
  end
  local tour = gagnant == 1 and 2 or 1
  lignes[#lignes + 1] = tostring(tour)
  lignes[#lignes + 1] = ""
  lignes[#lignes + 1] = tostring(gagnant)
  lignes[#lignes + 1] = ""
  lignes[#lignes + 1] = ""
  lignes[#lignes + 1] = ""
  lignes[#lignes + 1] = ""
  return concat(lignes, "\n")
end
push(helpers.runTest("resultat_partie : dames 8x8 et 10x10 — blancs gagnent (1-0)", function()
  local _list_0 = {
    8,
    10
  }
  for _index_0 = 1, #_list_0 do
    local taille = _list_0[_index_0]
    local d = CheckersModule.def_dames(taille)
    helpers.assertTrue(d.importer(position_finie(taille, 1)), "import gagnant 1")
    helpers.assertTrue(d.est_finie(), "partie finie (winner=1)")
    helpers.assertEqual(d.resultat_partie(), "1-0", tostring(taille) .. "x" .. tostring(taille) .. " : 1-0")
  end
end))
push(helpers.runTest("resultat_partie : dames 8x8 et 10x10 — noirs gagnent (0-1)", function()
  local _list_0 = {
    8,
    10
  }
  for _index_0 = 1, #_list_0 do
    local taille = _list_0[_index_0]
    local d = CheckersModule.def_dames(taille)
    helpers.assertTrue(d.importer(position_finie(taille, 2)), "import gagnant 2")
    helpers.assertTrue(d.est_finie(), "partie finie (winner=2)")
    helpers.assertEqual(d.resultat_partie(), "0-1", tostring(taille) .. "x" .. tostring(taille) .. " : 0-1")
  end
end))
push(helpers.runTest("resultat_partie : nil tant que la partie n'est pas finie", function()
  local d = CheckersModule.def_dames(8)
  d.nouvelle_partie_humaine()
  helpers.assertFalse(d.est_finie(), "partie non finie au départ")
  return helpers.assertEqual(d.resultat_partie(), nil, "nil si pas finie")
end))
if not helpers.report(results) then
  os.exit(1)
end
return print("All tests passed")
