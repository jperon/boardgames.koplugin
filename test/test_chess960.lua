local helpers = require("test.helpers")
local jeu = require("bg_echecs")
local CoupsUci = require("coups_uci")
local Fen = require("bg_fen")
local Pgn = require("bg_pgn")
local results = { }
local push
push = function(v)
  results[#results + 1] = v
end
local seen = { }
for n = 0, 959 do
  local p = jeu:generer_position_960(n)
  helpers.assertTrue(#p == 8, "longueur " .. tostring(n))
  seen[p] = true
end
local c = 0
for k, v in pairs(seen) do
  c = c + 1
end
helpers.assertEqual(c, 960, "positions distinctes")
helpers.assertEqual(jeu:generer_position_960(518), "RNBQKBNR", "n=518 classique")
print("chess960 OK")
local en
en = function(notation)
  local fichier = notation:sub(1, 1):byte() % 32
  local rangee = tonumber(notation:sub(2, 2))
  local p = jeu.plateau[9 - rangee] and jeu.plateau[9 - rangee][fichier]
  return (p and p._let) or "."
end
local pos
pos = function(notation)
  return {
    notation:sub(1, 1):byte() % 32,
    9 - tonumber(notation:sub(2, 2))
  }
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
local deplacer_noire
deplacer_noire = function(depart, arrivee)
  local x1, y1
  do
    local _obj_0 = pos(depart)
    x1, y1 = _obj_0[1], _obj_0[2]
  end
  local p = jeu.plateau[y1][x1]
  if not (p and p.couleur == 2) then
    error("pas de piece noire en " .. tostring(depart))
  end
  jeu.plateau[y1][x1] = false
  local x2, y2
  do
    local _obj_0 = pos(arrivee)
    x2, y2 = _obj_0[1], _obj_0[2]
  end
  jeu.plateau[y2][x2] = false
  p.position = pos(arrivee)
  jeu.plateau[y2][x2] = p
  return p
end
local nb_droits
nb_droits = function(couleur)
  if couleur == nil then
    couleur = 1
  end
  local n = 0
  for _ in pairs(jeu:droits_960(couleur)) do
    n = n + 1
  end
  return n
end
local jouer
jouer = function(depart, arrivee)
  jeu:toucher(pos(depart))
  return jeu:toucher(pos(arrivee))
end
push(helpers.runTest("roque 960 cote a : roi en b1 -> c1, tour a1 -> d1", function()
  jeu:disposer_960("RKBBNNQR")
  helpers.assertEqual(en("b1"), "R", "roi en b1")
  helpers.assertEqual(en("a1"), "T", "tour en a1")
  helpers.assertEqual(nb_droits(1), 2, "deux droits blancs au depart")
  vider("c1")
  vider("d1")
  jouer("b1", "a1")
  helpers.assertEqual(en("c1"), "R", "roi final en c1")
  helpers.assertEqual(en("d1"), "T", "tour finale en d1")
  helpers.assertEqual(en("b1"), ".", "b1 libere")
  helpers.assertEqual(en("a1"), ".", "a1 libere")
  return helpers.assertEqual(nb_droits(1), 0, "les deux droits blancs sont consommes")
end))
push(helpers.runTest("roque 960 cote h : roi deja en g1, seule la tour bouge", function()
  jeu:disposer_960("RNBBNQKR")
  helpers.assertEqual(en("g1"), "R", "roi deja en g1")
  helpers.assertEqual(en("h1"), "T", "tour en h1")
  vider("f1")
  jouer("g1", "h1")
  helpers.assertEqual(en("g1"), "R", "le roi reste en g1")
  helpers.assertEqual(en("f1"), "T", "la tour va en f1")
  return helpers.assertEqual(en("h1"), ".", "h1 libere")
end))
push(helpers.runTest("roque 960 : tour adjacente au roi (d1/e1 -> g1/f1)", function()
  jeu:disposer_960("RNBKRNQB")
  helpers.assertEqual(en("d1"), "R", "roi en d1")
  helpers.assertEqual(en("e1"), "T", "tour adjacente en e1")
  vider("f1")
  vider("g1")
  jouer("d1", "e1")
  helpers.assertEqual(en("g1"), "R", "roi final en g1")
  helpers.assertEqual(en("f1"), "T", "tour finale en f1")
  helpers.assertEqual(en("d1"), ".", "d1 libere")
  return helpers.assertEqual(en("e1"), ".", "e1 libere")
end))
push(helpers.runTest("roque 960 refuse : case traversee par le roi attaquee", function()
  jeu:disposer_960("RKBBNNQR")
  vider("c1")
  vider("d1")
  vider("c2")
  vider("c7")
  local tour_noire = jeu.plateau[1][8]
  vider("h8")
  tour_noire.position = pos("c8")
  jeu.plateau[1][3] = tour_noire
  helpers.assertTrue(jeu:case_menacee(pos("c1")), "c1 est bien attaquee")
  jouer("b1", "a1")
  helpers.assertEqual(en("b1"), "R", "le roi reste en b1")
  helpers.assertEqual(en("a1"), "T", "la tour reste en a1")
  return helpers.assertEqual(nb_droits(1), 2, "un refus ne consomme aucun droit")
end))
push(helpers.runTest("roque 960 refuse : droits perdus apres un coup de tour", function()
  jeu:disposer_960("RKBBNNQR")
  vider("a2")
  vider("a3")
  jouer("a1", "a3")
  helpers.assertEqual(en("a3"), "T", "la tour a quitte a1")
  helpers.assertEqual(nb_droits(1), 1, "seul le droit de la tour h1 subsiste")
  vider("c1")
  vider("d1")
  jouer("b1", "a1")
  helpers.assertEqual(en("b1"), "R", "le roi reste en b1")
  return helpers.assertEqual(en("c1"), ".", "le roi n'a pas atteint c1")
end))
push(helpers.runTest("roque 960 refuse : droits perdus apres un coup de roi", function()
  jeu:disposer_960("RKBBNNQR")
  vider("b2")
  jouer("b1", "b2")
  helpers.assertEqual(en("b2"), "R", "le roi a joue en b2")
  jouer("a7", "a6")
  jouer("b2", "b1")
  helpers.assertEqual(en("b1"), "R", "le roi est revenu en b1")
  helpers.assertEqual(nb_droits(1), 0, "un coup de roi perd les deux droits")
  vider("c1")
  vider("d1")
  jouer("b1", "a1")
  helpers.assertEqual(en("b1"), "R", "le roque est refuse")
  return helpers.assertEqual(en("a1"), "T", "la tour reste en a1")
end))
push(helpers.runTest("roque 960 : droit perdu quand la tour est prise sur sa case", function()
  jeu:disposer_960("RKBBNNQR")
  local tour_noire = jeu.plateau[1][8]
  vider("h8")
  tour_noire.position = pos("h2")
  vider("h2")
  jeu.plateau[7][8] = tour_noire
  jouer("a2", "a3")
  jouer("h2", "h1")
  helpers.assertEqual(en("h1"), "T", "la tour blanche h1 est prise")
  helpers.assertEqual(en("a1"), "T", "la tour a1 est intacte")
  return helpers.assertEqual(nb_droits(1), 1, "le droit de la tour h1 est perdu")
end))
push(helpers.runTest("roque 960 refuse : roi en echec (roi toujours en b1)", function()
  jeu:disposer_960("RKBBNNQR")
  vider("c1")
  vider("d1")
  vider("b2")
  vider("b3")
  deplacer_noire("h8", "b4")
  helpers.assertTrue(jeu:case_menacee(pos("b1")), "b1 (roi blanc) est attaquee")
  jouer("b1", "a1")
  helpers.assertEqual(en("b1"), "R", "le roi reste en b1")
  helpers.assertEqual(en("a1"), "T", "la tour reste en a1")
  helpers.assertEqual(en("c1"), ".", "le roi n'a pas atteint c1")
  return helpers.assertEqual(nb_droits(1), 2, "aucun droit consomme")
end))
push(helpers.runTest("roque 960 refuse : case d'arrivee de la tour occupee", function()
  jeu:disposer_960("RKBBNNQR")
  vider("c1")
  helpers.assertEqual(en("d1"), "F", "d1 occupee par le fou")
  jouer("b1", "a1")
  helpers.assertEqual(en("b1"), "R", "le roi reste en b1")
  helpers.assertEqual(en("a1"), "T", "la tour reste en a1")
  return helpers.assertEqual(en("d1"), "F", "le fou n'a pas bouge")
end))
push(helpers.runTest("roque 960 : echange roi f1 / tour g1 (croisement)", function()
  jeu:disposer_960("NNBBQKRR")
  helpers.assertEqual(en("f1"), "R", "roi en f1")
  helpers.assertEqual(en("g1"), "T", "tour adjacente en g1")
  jouer("f1", "g1")
  helpers.assertEqual(en("g1"), "R", "roi final en g1")
  helpers.assertEqual(en("f1"), "T", "tour finale en f1")
  return helpers.assertEqual(nb_droits(1), 0, "les droits sont consommes")
end))
push(helpers.runTest("roque 960 accepte : la tour traverse une case attaquee", function()
  jeu:disposer_960("RNBBNQKR")
  vider("f1")
  vider("f2")
  vider("f7")
  deplacer_noire("h8", "f8")
  helpers.assertTrue(jeu:case_menacee(pos("f1")), "f1 est attaquee")
  helpers.assertFalse(jeu:case_menacee(pos("g1")), "g1 (case du roi) est libre")
  jouer("g1", "h1")
  helpers.assertEqual(en("g1"), "R", "le roi reste en g1")
  helpers.assertEqual(en("f1"), "T", "la tour va en f1")
  return helpers.assertEqual(en("h1"), ".", "h1 libere")
end))
push(helpers.runTest("classique inchangee : commencer() desarme le 960", function()
  jeu:commencer()
  helpers.assertFalse(jeu.chess960, "commencer() rend une partie classique")
  helpers.assertEqual(jeu.droits_roque, nil, "aucun droit 960")
  helpers.assertEqual(en("e1"), "R", "roi classique en e1")
  local _list_0 = {
    "e2e4",
    "e7e5",
    "f1c4",
    "b8c6",
    "g1f3",
    "g8f6"
  }
  for _index_0 = 1, #_list_0 do
    local uci = _list_0[_index_0]
    local ok, err = CoupsUci.appliquer(jeu, uci)
    helpers.assertTrue(ok, "coup " .. tostring(uci) .. " joue (" .. tostring(err) .. ")")
  end
  local ok, err = CoupsUci.appliquer(jeu, "e1g1")
  helpers.assertTrue(ok, "petit roque classique accepte (" .. tostring(err) .. ")")
  helpers.assertEqual(en("g1"), "R", "roi classique en g1")
  helpers.assertEqual(en("f1"), "T", "tour classique en f1")
  helpers.assertEqual(en("e1"), ".", "e1 libere")
  return helpers.assertEqual(en("h1"), ".", "h1 libere")
end))
local moteur
moteur = function()
  return Pgn.nouveau_moteur()
end
local colonnes_droits
colonnes_droits = function(m, couleur)
  local cols = { }
  for col in pairs((m.droits_roque and m.droits_roque[couleur] or { })) do
    cols[#cols + 1] = col
  end
  table.sort(cols)
  return table.concat(cols, ",")
end
push(helpers.runTest("FEN 960 : FEN de depart Shredder pour le moteur UCI", function()
  helpers.assertEqual(Fen.exporter_depart_960("BBQNNRKR"), "bbqnnrkr/pppppppp/8/8/8/8/PPPPPPPP/BBQNNRKR w HFhf - 0 1", "position de depart en Shredder-FEN")
  helpers.assertEqual(Fen.exporter_depart_960("RNBQKBNR"), "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w HAha - 0 1", "une partie 960 a la disposition classique s'ecrit en 960")
  return helpers.assertEqual(Fen.exporter_depart_960("pas960!!"), nil, "chaine invalide : nil")
end))
push(helpers.runTest("FEN : disposer_960 retient la chaine de depart", function()
  local m = moteur()
  m:commencer("BBQNNRKR")
  helpers.assertEqual(m.chaine_960, "BBQNNRKR", "chaine portee par le jeu")
  helpers.assertEqual(Fen.exporter_depart_960(m.chaine_960), "bbqnnrkr/pppppppp/8/8/8/8/PPPPPPPP/BBQNNRKR w HFhf - 0 1")
  m:commencer()
  return helpers.assertEqual(m.chaine_960, nil, "partie classique : aucune chaine 960")
end))
push(helpers.runTest("FEN : position de depart classique inchangee (KQkq)", function()
  local m = moteur()
  m:commencer()
  helpers.assertEqual(Fen.exporter(m), "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1", "FEN de la position initiale")
  local _list_0 = {
    "g1f3",
    "g8f6",
    "h1g1",
    "f6g8"
  }
  for _index_0 = 1, #_list_0 do
    local uci = _list_0[_index_0]
    local ok, err = Pgn.appliquer(m, uci)
    helpers.assertTrue(ok, "coup " .. tostring(uci) .. " joue (" .. tostring(err) .. ")")
  end
  return helpers.assertEqual(Fen.champ_droits(m), "Qkq", "droit K perdu apres Rh1-g1")
end))
push(helpers.runTest("FEN 960 : droits ecrits en Shredder-FEN (colonnes des tours)", function()
  local m = moteur()
  m:commencer("BBQNNRKR")
  helpers.assertEqual(Fen.exporter(m), "bbqnnrkr/pppppppp/8/8/8/8/PPPPPPPP/BBQNNRKR w HFhf - 0 1", "FEN 960 en Shredder-FEN")
  helpers.assertEqual(colonnes_droits(m, 1), "6,8", "tours blanches f et h")
  return helpers.assertEqual(colonnes_droits(m, 2), "6,8", "tours noires f et h")
end))
push(helpers.runTest("FEN 960 : aller-retour position, trait, droits et journal", function()
  local m = moteur()
  m:commencer("RNBQKBNR")
  local _list_0 = {
    "g1f3",
    "g8f6",
    "b1c3",
    "b8c6"
  }
  for _index_0 = 1, #_list_0 do
    local uci = _list_0[_index_0]
    local ok, err = Pgn.appliquer(m, uci)
    helpers.assertTrue(ok, "coup " .. tostring(uci) .. " joue (" .. tostring(err) .. ")")
  end
  local texte = Fen.exporter(m)
  helpers.assertEqual(texte, "r1bqkb1r/pppppppp/2n2n2/8/8/2N2N2/PPPPPPPP/R1BQKB1R w HAha - 0 1", "position apres quatre coups de cavalier, droits 960 intacts")
  local r = moteur()
  local ok, err = Fen.charger(r, texte)
  helpers.assertTrue(ok, "chargement : " .. tostring(err))
  helpers.assertTrue(r.chess960, "droits en lettres de colonnes -> 960")
  helpers.assertEqual(r.chaine_960, nil, "rangee de fond abimee : la chaine n'est plus lisible dans le FEN")
  helpers.assertEqual(r:afficher(), m:afficher(), "meme plateau apres aller-retour")
  helpers.assertEqual(Fen.exporter(r), texte, "FEN identique apres aller-retour")
  helpers.assertEqual(colonnes_droits(r, 1), "1,8", "droits blancs relus")
  local r2 = moteur()
  ok, err = Fen.charger(r2, texte, {
    chess960 = true,
    chaine = "RNBQKBNR"
  })
  helpers.assertTrue(ok, "chargement avec chaine : " .. tostring(err))
  return helpers.assertEqual(r2.chaine_960, "RNBQKBNR", "chaine de depart relue")
end))
push(helpers.runTest("FEN 960 : droits partiels preserves a l'aller-retour", function()
  local m = moteur()
  m:commencer("BBQNNRKR")
  m.droits_roque[1][8] = nil
  local texte = Fen.exporter(m)
  helpers.assertEqual(texte, "bbqnnrkr/pppppppp/8/8/8/8/PPPPPPPP/BBQNNRKR w Fhf - 0 1", "droits partiels ecrits tels quels")
  local r = moteur()
  local ok, err = Fen.charger(r, texte)
  helpers.assertTrue(ok, "chargement : " .. tostring(err))
  helpers.assertEqual(colonnes_droits(r, 1), "6", "un seul droit blanc relu")
  helpers.assertEqual(colonnes_droits(r, 2), "6,8", "les deux droits noirs relus")
  return helpers.assertEqual(Fen.exporter(r), texte, "FEN identique apres aller-retour")
end))
push(helpers.runTest("FEN : X-FEN « KQkq » lu comme la tour la plus exterieure", function()
  local texte = "rkrbbnnq/pppppppp/8/8/8/8/PPPPPPPP/RKRBBNNQ w KQkq - 0 1"
  local r = moteur()
  local ok, err = Fen.charger(r, texte)
  helpers.assertTrue(ok, "chargement X-FEN : " .. tostring(err))
  helpers.assertTrue(r.chess960, "rangee de fond non classique -> 960")
  helpers.assertEqual(colonnes_droits(r, 1), "1,3", "tours a et c (les deux seules)")
  helpers.assertEqual(colonnes_droits(r, 2), "1,3", "idem pour les Noirs")
  helpers.assertEqual(r.chaine_960, "RKRBBNNQ", "chaine relue")
  helpers.assertEqual(Fen.exporter(r), "rkrbbnnq/pppppppp/8/8/8/8/PPPPPPPP/RKRBBNNQ w CAca - 0 1", "reecriture en Shredder-FEN")
  ok, err = Fen.charger(r, "rkrbbnnq/pppppppp/8/8/8/8/PPPPPPPP/RKRBBNNQ w Hh - 0 1")
  helpers.assertTrue(ok, "droit sans tour ignore : " .. tostring(err))
  return helpers.assertEqual(colonnes_droits(r, 1), "", "aucun droit blanc")
end))
push(helpers.runTest("FEN : prise en passant ecrite et relue", function()
  local m = moteur()
  m:commencer()
  local ok, err = Pgn.appliquer(m, "e2e4")
  helpers.assertTrue(ok, "e2e4 joue (" .. tostring(err) .. ")")
  helpers.assertEqual(Fen.exporter(m), "rnbqkbnr/pppppppp/8/8/4P3/8/PPPP1PPP/RNBQKBNR b KQkq e3 0 1", "case de prise en passant e3")
  local r = moteur()
  ok, err = Fen.charger(r, Fen.exporter(m))
  helpers.assertTrue(ok, "chargement : " .. tostring(err))
  helpers.assertTrue(r.prise_en_passant, "prise en passant armee")
  helpers.assertEqual(tostring(r.prise_en_passant.position), "e4", "pion vulnerable en e4")
  helpers.assertFalse(r.chess960, "position classique relue")
  return helpers.assertEqual(Fen.exporter(r), Fen.exporter(m), "FEN identique apres aller-retour")
end))
push(helpers.runTest("FEN : une position classique chargee reste classique", function()
  local r = moteur()
  local ok, err = Fen.charger(r, "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1")
  helpers.assertTrue(ok, "chargement : " .. tostring(err))
  helpers.assertFalse(r.chess960, "disposition classique ecrite KQkq -> classique")
  helpers.assertEqual(r.droits_roque, nil, "aucun droit 960")
  helpers.assertEqual(Fen.exporter(r), "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1", "reecriture classique inchangee")
  ok, err = Fen.charger(r, "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNB1KBNR w KQkq - 0 1")
  helpers.assertTrue(ok, "chargement : " .. tostring(err))
  helpers.assertFalse(r.chess960, "position non 960 -> partie classique")
  helpers.assertEqual(r.droits_roque, nil, "aucun droit 960")
  return helpers.assertEqual(Fen.exporter(r), "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNB1KBNR w KQkq - 0 1", "reecriture classique inchangee")
end))
local COUPS_960 = {
  "e1d3",
  "d8c6",
  "f1e1",
  "e8d6",
  "g1h1"
}
local rejouer_sur
rejouer_sur = function(m, coups)
  for _index_0 = 1, #coups do
    local uci = coups[_index_0]
    local ok, err = Pgn.appliquer(m, uci)
    helpers.assertTrue(ok, "coup " .. tostring(uci) .. " joue (" .. tostring(err) .. ")")
  end
end
push(helpers.runTest("PGN 960 : en-tetes Variant/SetUp/FEN et roque O-O", function()
  local texte, err = Pgn.exporter(COUPS_960, {
    Result = "*"
  }, {
    chaine = "BBQNNRKR"
  })
  helpers.assertTrue(texte, "export : " .. tostring(err))
  local _list_0 = {
    "[Variant \"Chess960\"]",
    "[SetUp \"1\"]",
    "[FEN \"bbqnnrkr/pppppppp/8/8/8/8/PPPPPPPP/BBQNNRKR w HFhf - 0 1\"]"
  }
  for _index_0 = 1, #_list_0 do
    local ligne = _list_0[_index_0]
    helpers.assertTrue(texte:find(ligne, 1, true), "en-tete " .. tostring(ligne))
  end
  helpers.assertTrue(texte:find("3. O-O", 1, true), "roque note O-O (" .. tostring(texte) .. ")")
  return helpers.assertFalse(texte:find("xh1", 1, true), "le roi qui rejoint sa tour n'est pas une prise")
end))
push(helpers.runTest("PGN 960 : relecture d'une partie venue de son en-tete FEN", function()
  local texte, err = Pgn.exporter(COUPS_960, {
    Result = "*"
  }, {
    chaine = "BBQNNRKR"
  })
  helpers.assertTrue(texte, "export : " .. tostring(err))
  local r
  r, err = Pgn.importer(texte)
  helpers.assertTrue(r, "import : " .. tostring(err))
  helpers.assertEqual(table.concat(r.coups, " "), table.concat(COUPS_960, " "), "les memes coups sont relus")
  helpers.assertTrue(r.chess960, "partie relue en 960")
  helpers.assertEqual(r.chaine_960, "BBQNNRKR", "chaine de depart relue")
  helpers.assertEqual(r.entetes.Variant, "Chess960", "en-tete Variant relu")
  helpers.assertEqual(r.entetes.SetUp, "1", "en-tete SetUp relu")
  local m = moteur()
  m:commencer("BBQNNRKR")
  rejouer_sur(m, COUPS_960)
  local r2 = moteur()
  local ok
  ok, err = Fen.charger(r2, r.fen_depart, {
    chess960 = true
  })
  helpers.assertTrue(ok, "FEN de depart relue (" .. tostring(err) .. ")")
  rejouer_sur(r2, r.coups)
  helpers.assertEqual(r2:afficher(), m:afficher(), "meme position finale")
  return helpers.assertEqual(colonnes_droits(r2, 1), "", "droits blancs consommes par le roque")
end))
push(helpers.runTest("PGN 960 : roque d'une colonne et grand roque (FEN de depart)", function()
  local texte, err = Pgn.exporter({
    "f1g1"
  }, {
    Result = "*"
  }, {
    fen = "r5kr/pppppppp/8/8/8/8/PPPPPPPP/5K1R w Hh - 0 1"
  })
  helpers.assertTrue(texte, "export : " .. tostring(err))
  helpers.assertTrue(texte:find("[FEN \"r5kr/pppppppp/8/8/8/8/PPPPPPPP/5K1R w Hh - 0 1\"]", 1, true), "FEN de depart recopiee")
  helpers.assertTrue(texte:find("1. O-O", 1, true), "petit roque note O-O (" .. tostring(texte) .. ")")
  local r
  r, err = Pgn.importer(texte)
  helpers.assertTrue(r, "import : " .. tostring(err))
  helpers.assertEqual(table.concat(r.coups, " "), "f1g1", "coup de roque relu")
  texte, err = Pgn.exporter({
    "c1b1"
  }, {
    Result = "*"
  }, {
    fen = "r6k/pppppppp/8/8/8/8/PPPPPPPP/1RK5 w B - 0 1"
  })
  helpers.assertTrue(texte, "export : " .. tostring(err))
  helpers.assertTrue(texte:find("1. O-O-O", 1, true), "grand roque note O-O-O (" .. tostring(texte) .. ")")
  r, err = Pgn.importer(texte)
  helpers.assertTrue(r, "import : " .. tostring(err))
  return helpers.assertEqual(table.concat(r.coups, " "), "c1b1", "grand roque relu")
end))
if not helpers.report(results) then
  os.exit(1)
end
return print("All tests passed")
