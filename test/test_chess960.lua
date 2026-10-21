local helpers = require("test.helpers")
local jeu = require("bg_echecs")
local CoupsUci = require("coups_uci")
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
if not helpers.report(results) then
  os.exit(1)
end
return print("All tests passed")
