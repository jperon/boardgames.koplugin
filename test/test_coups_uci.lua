local helpers = require("test.helpers")
local jeu = require("bg_echecs")
local CoupsUci = require("coups_uci")
local sub, len
do
  local _obj_0 = require(".bg_utf8")
  sub, len = _obj_0.sub, _obj_0.len
end
local results = { }
local push
push = function(v)
  results[#results + 1] = v
end
local pos
pos = function(notation)
  local fichier = notation:sub(1, 1):byte() % 32
  local rangee = tonumber(notation:sub(2, 2))
  return {
    fichier,
    9 - rangee
  }
end
local replace_col
replace_col = function(s, x, ch)
  return sub(s, 1, x - 1) .. ch .. sub(s, x + 1, len(s))
end
local preparer
preparer = function(lignes, joueur)
  jeu.historique = {
    { }
  }
  jeu:creer_plateau(lignes)
  jeu.joueur = joueur
  jeu.piece = nil
  jeu.depart = nil
  jeu.a_promouvoir = nil
  jeu.prise_en_passant = nil
  jeu.sans_verification = false
  return true
end
local piece_en
piece_en = function(notation)
  local p = pos(notation)
  local cellule = jeu.plateau[p[2]] and jeu.plateau[p[2]][p[1]]
  return (cellule and cellule._let) or nil
end
local rois
rois = function()
  local lignes
  do
    local _accum_0 = { }
    local _len_0 = 1
    for i = 1, 8 do
      _accum_0[_len_0] = "        "
      _len_0 = _len_0 + 1
    end
    lignes = _accum_0
  end
  lignes[1] = replace_col(lignes[1], 8, "♔")
  lignes[8] = replace_col(lignes[8], 1, "♚")
  return lignes
end
push(helpers.runTest("case_depuis_uci / uci_depuis_case", function()
  helpers.assertEqual(CoupsUci.case_depuis_uci("e2")[1], 5)
  helpers.assertEqual(CoupsUci.case_depuis_uci("e2")[2], 7)
  helpers.assertEqual(CoupsUci.case_depuis_uci("a8")[1], 1)
  helpers.assertEqual(CoupsUci.case_depuis_uci("a8")[2], 1)
  helpers.assertEqual(CoupsUci.case_depuis_uci("h1")[2], 8)
  helpers.assertEqual(CoupsUci.uci_depuis_case({
    5,
    7
  }), "e2")
  helpers.assertEqual(CoupsUci.uci_depuis_case({
    1,
    1
  }), "a8")
  helpers.assertEqual(CoupsUci.uci_depuis_case({
    8,
    8
  }), "h1")
  helpers.assertEqual(CoupsUci.case_depuis_uci("z9"), nil)
  helpers.assertEqual(CoupsUci.case_depuis_uci("ee"), nil)
  return helpers.assertEqual(CoupsUci.uci_depuis_case({
    0,
    3
  }), nil)
end))
push(helpers.runTest("vers_uci : coup simple, capture, roque, promotion", function()
  helpers.assertEqual(CoupsUci.vers_uci({
    5,
    7
  }, {
    5,
    5
  }), "e2e4")
  helpers.assertEqual(CoupsUci.vers_uci({
    5,
    5
  }, {
    4,
    4
  }), "e4d5")
  helpers.assertEqual(CoupsUci.vers_uci({
    5,
    8
  }, {
    7,
    8
  }), "e1g1")
  helpers.assertEqual(CoupsUci.vers_uci({
    5,
    8
  }, {
    3,
    8
  }), "e1c1")
  helpers.assertEqual(CoupsUci.vers_uci({
    5,
    2
  }, {
    5,
    1
  }, "q"), "e7e8q")
  helpers.assertEqual(CoupsUci.vers_uci({
    5,
    2
  }, {
    5,
    1
  }, jeu.Dame), "e7e8q")
  helpers.assertEqual(CoupsUci.vers_uci({
    5,
    2
  }, {
    5,
    1
  }, jeu.Tour), "e7e8r")
  helpers.assertEqual(CoupsUci.vers_uci({
    5,
    2
  }, {
    5,
    1
  }, jeu.Fou), "e7e8b")
  return helpers.assertEqual(CoupsUci.vers_uci({
    5,
    2
  }, {
    5,
    1
  }, jeu.Cavalier), "e7e8n")
end))
push(helpers.runTest("historique_vers_uci (paires et plateau)", function()
  local hist = {
    {
      "Pe2-e4",
      "Pe7-e5"
    },
    {
      "Cg1-f3",
      "Cb8-c6"
    },
    {
      "Pe4xd5"
    }
  }
  helpers.assertEqual(table.concat(CoupsUci.historique_vers_uci(hist), " "), "e2e4 e7e5 g1f3 b8c6 e4d5")
  helpers.assertEqual(table.concat(CoupsUci.historique_vers_uci({
    "Pe2-e4",
    "Re1-g1"
  }), " "), "e2e4 e1g1")
  return helpers.assertEqual(CoupsUci.historique_vers_uci({
    {
      "Pe7-e8"
    }
  })[1], "e7e8q")
end))
push(helpers.runTest("application : coup simple e2e4", function()
  local lignes = rois()
  lignes[2] = replace_col(lignes[2], 5, "♙")
  preparer(lignes, 1)
  local ok, err = CoupsUci.appliquer(jeu, "e2e4")
  helpers.assertTrue(ok, "appliquer doit réussir : " .. tostring(err))
  helpers.assertEqual(piece_en("e4"), "P")
  return helpers.assertEqual(piece_en("e2"), nil)
end))
push(helpers.runTest("application : capture e4d5", function()
  local lignes = rois()
  lignes[4] = replace_col(lignes[4], 5, "♙")
  lignes[5] = replace_col(lignes[5], 4, "♟")
  preparer(lignes, 1)
  local ok, err = CoupsUci.appliquer(jeu, "e4d5")
  helpers.assertTrue(ok, "capture doit réussir : " .. tostring(err))
  helpers.assertEqual(piece_en("d5"), "P")
  return helpers.assertEqual(piece_en("d4"), nil)
end))
push(helpers.runTest("application : petit roque blanc e1g1", function()
  local lignes = rois()
  lignes[1] = replace_col(lignes[1], 5, "♔")
  lignes[1] = replace_col(lignes[1], 8, "♖")
  preparer(lignes, 1)
  local ok, err = CoupsUci.appliquer(jeu, "e1g1")
  helpers.assertTrue(ok, "petit roque doit réussir : " .. tostring(err))
  helpers.assertEqual(piece_en("g1"), "R")
  helpers.assertEqual(piece_en("f1"), "T")
  return helpers.assertEqual(piece_en("e1"), nil)
end))
push(helpers.runTest("application : grand roque noir e8c8", function()
  local lignes = rois()
  lignes[8] = replace_col(lignes[8], 5, "♚")
  lignes[8] = replace_col(lignes[8], 1, "♜")
  preparer(lignes, 2)
  local ok, err = CoupsUci.appliquer(jeu, "e8c8")
  helpers.assertTrue(ok, "grand roque noir doit réussir : " .. tostring(err))
  helpers.assertEqual(piece_en("c8"), "R")
  helpers.assertEqual(piece_en("d8"), "T")
  return helpers.assertEqual(piece_en("e8"), nil)
end))
local piece_a
piece_a = function(notation)
  local x, y
  do
    local _obj_0 = pos(notation)
    x, y = _obj_0[1], _obj_0[2]
  end
  return jeu.plateau[y] and jeu.plateau[y][x]
end
local vider
vider = function(notation)
  local x, y
  do
    local _obj_0 = pos(notation)
    x, y = _obj_0[1], _obj_0[2]
  end
  jeu.plateau[y][x] = false
end
push(helpers.runTest("roque 960 : conversion UCI « roi prend sa tour »", function()
  jeu:disposer_960("RKBBNNQR")
  vider("c1")
  vider("d1")
  helpers.assertEqual(CoupsUci.vers_uci_roque_960(jeu, piece_a("b1"), pos("a1")), "b1a1")
  jeu:disposer_960("NNBBQKRR")
  helpers.assertEqual(CoupsUci.vers_uci_roque_960(jeu, piece_a("f1"), pos("g1")), "f1g1")
  jeu:disposer_960("RNBBNQKR")
  vider("f1")
  helpers.assertEqual(CoupsUci.vers_uci_roque_960(jeu, piece_a("g1"), pos("h1")), "g1h1")
  jeu:disposer_960("RNBBNQKR")
  vider("f1")
  helpers.assertEqual(CoupsUci.vers_uci_roque_960(jeu, piece_a("g1"), pos("f1")), nil, "un pas ordinaire du roi n'est pas un roque")
  jeu:commencer()
  return helpers.assertEqual(CoupsUci.vers_uci_roque_960(jeu, piece_a("e1"), pos("g1")), nil, "en classique, aucun roque n'est converti")
end))
push(helpers.runTest("roque 960 : application d'un coup UCI « roi prend sa tour »", function()
  jeu:disposer_960("RKBBNNQR")
  vider("c1")
  vider("d1")
  local ok, err = CoupsUci.appliquer(jeu, "b1a1")
  helpers.assertTrue(ok, "b1a1 doit réussir : " .. tostring(err))
  helpers.assertEqual(piece_en("c1"), "R", "roi final en c1")
  helpers.assertEqual(piece_en("d1"), "T", "tour finale en d1")
  helpers.assertEqual(piece_en("b1"), nil, "b1 libéré")
  helpers.assertEqual(piece_en("a1"), nil, "a1 libéré")
  helpers.assertEqual(jeu.historique[1][1], "Rb1-a1", "historique en notation 960")
  jeu:disposer_960("RNBBNQKR")
  vider("f1")
  ok, err = CoupsUci.appliquer(jeu, "g1h1")
  helpers.assertTrue(ok, "g1h1 doit réussir : " .. tostring(err))
  helpers.assertEqual(piece_en("g1"), "R", "le roi reste en g1")
  helpers.assertEqual(piece_en("f1"), "T", "la tour va en f1")
  helpers.assertEqual(piece_en("h1"), nil, "h1 libéré")
  helpers.assertEqual(jeu.historique[1][1], "Rg1-h1", "historique roi -> tour")
  jeu:disposer_960("NNBBQKRR")
  ok, err = CoupsUci.appliquer(jeu, "f1g1")
  helpers.assertTrue(ok, "f1g1 doit réussir : " .. tostring(err))
  helpers.assertEqual(piece_en("g1"), "R")
  return helpers.assertEqual(piece_en("f1"), "T")
end))
push(helpers.runTest("historique_vers_uci : partie 960, roque roi -> tour", function()
  jeu:disposer_960("RKBBNNQR")
  vider("c1")
  vider("d1")
  local ok, err = CoupsUci.appliquer(jeu, "b1a1")
  helpers.assertTrue(ok, "b1a1 joué (" .. tostring(err) .. ")")
  ok, err = CoupsUci.appliquer(jeu, "a7a6")
  helpers.assertTrue(ok, "a7a6 joué (" .. tostring(err) .. ")")
  helpers.assertEqual(table.concat(CoupsUci.historique_vers_uci(jeu.historique), " "), "b1a1 a7a6", "le roque 960 garde la forme roi -> tour")
  jeu:disposer_960("RKBBNNQR")
  vider("c1")
  vider("d1")
  jeu:toucher(pos("b1"))
  jeu:toucher(pos("c1"))
  helpers.assertEqual(jeu.historique[1][1], "Rb1-a1", "historique normalisé")
  return helpers.assertEqual(table.concat(CoupsUci.historique_vers_uci(jeu.historique), " "), "b1a1", "même UCI après un clic sur la case finale du roi")
end))
push(helpers.runTest("UCI_Chess960 : setoption envoyée seulement au changement", function()
  local Uci = require("bg_uci")
  local FauxMoteur = require("test.faux_moteur")
  local m = FauxMoteur.nouveau()
  local u = Uci.nouveau(m)
  u:demarrer()
  local avant = #m.envoyees
  helpers.assertEqual(u:chess960(true), true)
  helpers.assertEqual(#m.envoyees, avant + 1, "une commande pour activer")
  helpers.assertEqual(m.envoyees[#m.envoyees], "setoption name UCI_Chess960 value true")
  helpers.assertEqual(u:chess960(true), true)
  helpers.assertEqual(#m.envoyees, avant + 1, "aucune commande répétée")
  helpers.assertEqual(u:chess960(false), false)
  helpers.assertEqual(m.envoyees[#m.envoyees], "setoption name UCI_Chess960 value false")
  local n = #m.envoyees
  u:chess960(false)
  return helpers.assertEqual(#m.envoyees, n, "false n'est pas réémis")
end))
push(helpers.runTest("UCI_Chess960 : option avant la position, activée en 960 seulement", function()
  local AdversaireUci = require("adversaire_uci")
  local FauxMoteur = require("test.faux_moteur")
  local FauxUIManager = require("test.faux_uimanager")
  local sh = "bbqnnrkr/pppppppp/8/8/8/8/PPPPPPPP/BBQNNRKR w HFhf - 0 1"
  local m = FauxMoteur.nouveau()
  local adv = AdversaireUci.nouveau({
    niveau = 5,
    uimanager = FauxUIManager.nouveau(),
    transport = m
  })
  local ok, err = adv:demarrer()
  helpers.assertTrue(ok, "le faux moteur démarre : " .. tostring(err))
  adv:reflechir({
    coups_uci = {
      "b1a1"
    },
    fen = sh,
    chess960 = true
  }, function() end)
  local i_option, i_position = nil, nil
  for i = 1, #m.envoyees do
    local l = m.envoyees[i]
    if l == "setoption name UCI_Chess960 value true" then
      i_option = i
    end
    if l == "position fen " .. tostring(sh) .. " moves b1a1" then
      i_position = i
    end
  end
  helpers.assertTrue(i_option ~= nil, "option 960 envoyée")
  helpers.assertTrue(i_position ~= nil, "position fen 960 envoyée")
  helpers.assertTrue(i_option < i_position, "setoption avant position")
  adv:fermer()
  local m2 = FauxMoteur.nouveau()
  local adv2 = AdversaireUci.nouveau({
    niveau = 5,
    uimanager = FauxUIManager.nouveau(),
    transport = m2
  })
  ok, err = adv2:demarrer()
  helpers.assertTrue(ok, "le faux moteur démarre : " .. tostring(err))
  adv2:reflechir({
    coups_uci = {
      "e2e4"
    }
  }, function() end)
  local classique = false
  local _list_0 = m2.envoyees
  for _index_0 = 1, #_list_0 do
    local l = _list_0[_index_0]
    helpers.assertTrue(l ~= "setoption name UCI_Chess960 value true", "aucune activation 960 en classique")
    if l == "position startpos moves e2e4" then
      classique = true
    end
  end
  helpers.assertTrue(classique, "position startpos en classique")
  return adv2:fermer()
end))
push(helpers.runTest("application : prise en passant", function()
  local lignes = rois()
  lignes[5] = replace_col(lignes[5], 5, "♙")
  lignes[7] = replace_col(lignes[7], 4, "♟")
  preparer(lignes, 2)
  local ok, err = CoupsUci.appliquer(jeu, "d7d5")
  helpers.assertTrue(ok, "d7d5 doit réussir : " .. tostring(err))
  jeu.joueur = 1
  ok, err = CoupsUci.appliquer(jeu, "e5d6")
  helpers.assertTrue(ok, "prise en passant doit réussir : " .. tostring(err))
  helpers.assertEqual(piece_en("d6"), "P")
  return helpers.assertEqual(piece_en("d5"), nil, "le pion noir doit disparaître")
end))
local promotion
promotion = function(classe, lettre)
  local lignes = rois()
  lignes[7] = replace_col(lignes[7], 5, "♙")
  preparer(lignes, 1)
  local ok, err = CoupsUci.appliquer(jeu, "e7e8" .. tostring(lettre))
  helpers.assertTrue(ok, "promotion " .. tostring(lettre) .. " doit réussir : " .. tostring(err))
  local piece = jeu.plateau[pos("e8")[2]][pos("e8")[1]]
  helpers.assertTrue(piece ~= nil, "une pièce doit apparaître en e8")
  helpers.assertEqual(piece._let, classe._let, "promotion " .. tostring(lettre) .. " : mauvaise pièce")
  return helpers.assertEqual(piece.couleur, 1, "la pièce promue reste blanche")
end
push(helpers.runTest("application : promotion en dame (e7e8q)", function()
  return promotion(jeu.Dame, "q")
end))
push(helpers.runTest("application : promotion en tour (e7e8r)", function()
  return promotion(jeu.Tour, "r")
end))
push(helpers.runTest("application : promotion en fou (e7e8b)", function()
  return promotion(jeu.Fou, "b")
end))
push(helpers.runTest("application : promotion en cavalier (e7e8n)", function()
  return promotion(jeu.Cavalier, "n")
end))
push(helpers.runTest("application : coup illégal refusé sans planter", function()
  local lignes = rois()
  lignes[2] = replace_col(lignes[2], 5, "♙")
  preparer(lignes, 1)
  local ok, err = CoupsUci.appliquer(jeu, "e2e5")
  helpers.assertFalse(ok)
  helpers.assertTrue(err, "un message doit expliquer le refus")
  return helpers.assertEqual(piece_en("e2"), "P", "le pion ne doit pas bouger")
end))
push(helpers.runTest("orientation : écran <-> jeu, deux vues", function()
  helpers.assertEqual(CoupsUci.ecran_vers_jeu(1, 1, false)[1], 1)
  helpers.assertEqual(CoupsUci.ecran_vers_jeu(1, 1, false)[2], 1)
  helpers.assertEqual(CoupsUci.ecran_vers_jeu(1, 1, true)[1], 8)
  helpers.assertEqual(CoupsUci.ecran_vers_jeu(1, 1, true)[2], 8)
  helpers.assertEqual(CoupsUci.ecran_vers_jeu(8, 8, true)[1], 1)
  helpers.assertEqual(CoupsUci.ecran_vers_jeu(8, 8, true)[2], 1)
  local _list_0 = {
    false,
    true
  }
  for _index_0 = 1, #_list_0 do
    local retourne = _list_0[_index_0]
    for c = 1, 8 do
      for r = 1, 8 do
        local j = CoupsUci.ecran_vers_jeu(c, r, retourne)
        local e = CoupsUci.jeu_vers_ecran(j, retourne)
        helpers.assertEqual(e[1], c)
        helpers.assertEqual(e[2], r)
      end
    end
  end
end))
if not helpers.report(results) then
  os.exit(1)
end
return print("All tests passed")
