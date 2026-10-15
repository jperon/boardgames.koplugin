local helpers = require("test.helpers")
local concat
concat = table.concat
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
    blits = { }
  }, BB)
end
BB.fill = function()
  return nil
end
BB.paintCircle = function()
  return nil
end
BB.paintRect = function()
  return nil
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
local dessiner_blits
dessiner_blits = function(d, aide)
  local bb = BB.new(800, 800)
  d.dessiner(bb, 100, {
    nuit = false,
    orientation = false,
    u = 100,
    aide = aide
  })
  return #bb.blits
end
local results = { }
local push
push = function(v)
  results[#results + 1] = v
end
local decouper
decouper = function(s)
  local _accum_0 = { }
  local _len_0 = 1
  for l in (s .. "\n"):gmatch("([^\n]*)\n") do
    _accum_0[_len_0] = l
    _len_0 = _len_0 + 1
  end
  return _accum_0
end
local SAUV_10 = table.concat({
  "10",
  "0000000000",
  "0000000000",
  "0000000003",
  "1000000000",
  "0101000000",
  "1000000000",
  "0000000000",
  "0000000000",
  "0000010000",
  "0000000000",
  "2",
  "",
  "1",
  "",
  "",
  "",
  ""
}, "\n")
push(helpers.runTest("import 10x10 finie (vainqueur 1) : pas d'erreur, winner 1", function()
  local d = CheckersModule.def_dames(10)
  helpers.assertEqual(d.importer(SAUV_10), true, "import réussi")
  helpers.assertTrue(d.est_finie(), "partie déclarée finie")
  local lignes = decouper(d.exporter())
  return helpers.assertEqual(lignes[14], "1", "vainqueur conservé")
end))
push(helpers.runTest("import : chaîne vide refusée", function()
  local d = CheckersModule.def_dames(8)
  helpers.assertFalse(d.importer(""), "chaîne vide -> false")
  return helpers.assertFalse(d.importer(nil), "nil -> false")
end))
push(helpers.runTest("aller-retour export/import/export 8x8 (selection vide)", function()
  local d = CheckersModule.def_dames(8)
  local s1 = d.exporter()
  helpers.assertEqual(d.importer(s1), true, "import")
  return helpers.assertEqual(d.exporter(), s1, "export stable")
end))
push(helpers.runTest("aller-retour export/import/export 10x10 (selection vide)", function()
  local d = CheckersModule.def_dames(10)
  local s1 = d.exporter()
  helpers.assertEqual(d.importer(s1), true, "import")
  return helpers.assertEqual(d.exporter(), s1, "export stable")
end))
push(helpers.runTest("aller-retour avec une piece selectionnee (8x8)", function()
  local d = CheckersModule.def_dames(8)
  d.tap(1, 6)
  local s1 = d.exporter()
  local lignes = decouper(s1)
  helpers.assertEqual(lignes[11], "1,6", "selection exportée")
  helpers.assertEqual(d.importer(s1), true, "import")
  return helpers.assertEqual(d.exporter(), s1, "export stable")
end))
push(helpers.runTest("export : piece active, parcours, prises et journal en fin de fichier", function()
  local d = CheckersModule.def_dames(8)
  local lignes = decouper(d.exporter())
  helpers.assertEqual(#lignes, 16, "taille + 8 rangees + 7 lignes d'etat")
  helpers.assertEqual(lignes[11], "", "selection vide")
  helpers.assertEqual(lignes[12], "0", "aucun vainqueur")
  helpers.assertEqual(lignes[13], "", "piece active vide")
  helpers.assertEqual(lignes[14], "", "parcours vide")
  helpers.assertEqual(lignes[15], "", "aucune case prise")
  helpers.assertEqual(lignes[16], "", "journal vide")
  d.tap(1, 6)
  d.tap(2, 5)
  lignes = decouper(d.exporter())
  return helpers.assertEqual(lignes[16], concat(d.coups(), "|"), "le journal occupe la derniere ligne")
end))
push(helpers.runTest("export : les cases prises apparaissent en cours de rafle", function()
  local d = CheckersModule.def_dames(8)
  local position = table.concat({
    "8",
    "00000000",
    "00000000",
    "00000000",
    "00200000",
    "00000000",
    "00002000",
    "00000100",
    "00000000",
    "1",
    "",
    "",
    "",
    "",
    "",
    ""
  }, "\n")
  helpers.assertEqual(d.importer(position), true, "import position")
  helpers.assertEqual(d.joueur_au_trait(), 1, "les blancs au trait")
  helpers.assertFalse(d.tap(6, 7), "selection du pion (aucun changement d'etat)")
  helpers.assertFalse(d.tap(6, 7), "re-toucher la même pièce déselectionne")
  helpers.assertFalse(d.tap(6, 7), "puis reselectionne")
  helpers.assertTrue(d.tap(4, 5), "première prise jouée")
  local lignes = decouper(d.exporter())
  helpers.assertEqual(lignes[13], "4,5", "la piece active est en 4,5")
  helpers.assertEqual(lignes[14], "f2 d4", "parcours en cours")
  helpers.assertEqual(lignes[15], "5,6", "la case prise est listee")
  helpers.assertEqual(lignes[16], "", "journal tant que la rafle n'est pas finie")
  helpers.assertTrue(d.tap(2, 3), "seconde prise : rafle terminee")
  lignes = decouper(d.exporter())
  helpers.assertEqual(lignes[13], "", "plus de piece active")
  helpers.assertEqual(lignes[14], "", "plus de parcours")
  helpers.assertEqual(lignes[15], "", "plus de case prise")
  return helpers.assertEqual(lignes[16], "f2 d4 b6", "journal de la rafle terminee")
end))
push(helpers.runTest("touch-move : une piece selectionnee doit etre jouee", function()
  local d = CheckersModule.def_dames(8)
  helpers.assertFalse(d.tap(1, 6), "selection du pion (aucun changement d'etat)")
  helpers.assertFalse(d.tap(3, 6), "pas de changement de piece (touch-move)")
  helpers.assertFalse(d.tap(1, 7), "pas de changement de piece (touch-move)")
  helpers.assertFalse(d.tap(1, 6), "re-toucher la même pièce deselectionne")
  helpers.assertFalse(d.tap(1, 6), "puis reselectionne")
  return helpers.assertTrue(d.tap(2, 5), "le pion selectionne est joué")
end))
push(helpers.runTest("import : un fichier tronque (format anterieur) est refuse", function()
  local d = CheckersModule.def_dames(8)
  local lignes = decouper(d.exporter())
  helpers.assertEqual(#lignes, 16, "format etendu : N + 8 lignes")
  local court = { }
  for i = 1, 15 do
    court[i] = lignes[i]
  end
  helpers.assertFalse(d.importer(table.concat(court, "\n")), "format anterieur refuse")
  helpers.assertEqual(d.exporter(), table.concat(lignes, "\n"), "etat inchange")
  court = { }
  for i = 1, 14 do
    court[i] = lignes[i]
  end
  helpers.assertFalse(d.importer(table.concat(court, "\n")), "format incomplet refuse")
  return helpers.assertEqual(d.exporter(), table.concat(lignes, "\n"), "etat toujours inchange")
end))
push(helpers.runTest("joueur_au_trait : expose le trait du moteur", function()
  local d = CheckersModule.def_dames(8)
  helpers.assertEqual(d.joueur_au_trait(), 1, "les blancs au trait au depart")
  local d2 = CheckersModule.def_dames(10)
  helpers.assertEqual(d2.importer(SAUV_10), true, "import")
  return helpers.assertEqual(d2.joueur_au_trait(), 2, "les noirs au trait")
end))
push(helpers.runTest("aucun bouton extra « Coups » (option commune a la place)", function()
  local _list_0 = {
    8,
    10
  }
  for _index_0 = 1, #_list_0 do
    local taille = _list_0[_index_0]
    local d = CheckersModule.def_dames(taille)
    local noms
    do
      local _accum_0 = { }
      local _len_0 = 1
      local _list_1 = d.boutons_extra
      for _index_1 = 1, #_list_1 do
        local b = _list_1[_index_1]
        _accum_0[_len_0] = b.nom
        _len_0 = _len_0 + 1
      end
      noms = _accum_0
    end
    local pas_de_coups = true
    for _index_1 = 1, #noms do
      local n = noms[_index_1]
      if n == "Coups" then
        pas_de_coups = false
      end
    end
    helpers.assertTrue(pas_de_coups, "pas d'extra « Coups » en " .. tostring(taille) .. "x" .. tostring(taille))
    local capture = false
    for _index_1 = 1, #noms do
      local n = noms[_index_1]
      if n == "Capture" then
        capture = true
      end
    end
    helpers.assertTrue(capture, "l'extra « Capture » reste en " .. tostring(taille) .. "x" .. tostring(taille))
  end
end))
push(helpers.runTest("dessin : les points de coup n'apparaissent que si ctx.aide", function()
  local d = CheckersModule.def_dames(8)
  d.tap(3, 6)
  local sans = dessiner_blits(d, false)
  local avec = dessiner_blits(d, true)
  helpers.assertTrue(sans > 0, "les pieces sont bien dessinees sans l'aide")
  return helpers.assertTrue(avec > sans, "les destinations s'ajoutent quand l'aide est activee")
end))
local NullesDames = require("bg_nulles_dames").NullesDames
local position_quantite = table.concat({
  "10",
  "0000000000",
  "0000000000",
  "0000000000",
  "0000100000",
  "0004020000",
  "0000000000",
  "0400020000",
  "0000000000",
  "0002000000",
  "0000000000",
  "1",
  "",
  "",
  "",
  "",
  "",
  ""
}, "\n")
push(helpers.runTest("prise majoritaire : seules les rafles maximales sont proposees", function()
  local d = CheckersModule.def_dames(10)
  helpers.assertEqual(d.importer(position_quantite), true, "import position")
  d.tap(5, 4)
  helpers.assertTrue(d.tap(7, 6), "1re prise (f6)")
  helpers.assertTrue(d.tap(5, 8), "2e prise (f4)")
  helpers.assertTrue(d.tap(3, 10), "3e prise (d2)")
  local lignes = decouper(d.exporter())
  helpers.assertEqual(lignes[15], "", "rafle terminee")
  helpers.assertEqual(lignes[16], "", "parcours vide")
  helpers.assertEqual(lignes[17], "", "aucune case prise")
  helpers.assertEqual(lignes[18], "e7 g5 e3 c1", "journal de la rafle de 3 prises")
  return helpers.assertEqual(lignes[11]:sub(3, 3), "1", "pion reste pion")
end))
push(helpers.runTest("promotion : pion couronne a l arrivee sur la derniere rangee", function()
  local d = CheckersModule.def_dames(10)
  local position = table.concat({
    "10",
    "0000000000",
    "0020000000",
    "0001000000",
    "0000000000",
    "0000000000",
    "0000000000",
    "0000000000",
    "0000000000",
    "0000000000",
    "0000000000",
    "1",
    "",
    "",
    "",
    "",
    "",
    ""
  }, "\n")
  helpers.assertEqual(d.importer(position), true, "import position")
  helpers.assertFalse(d.tap(4, 3), "selection du pion (validation)")
  helpers.assertTrue(d.tap(2, 1), "prise : le pion arrive en (2,1)")
  local lignes = decouper(d.exporter())
  helpers.assertEqual(lignes[2]:sub(2, 2), "3", "pion couronne en (2,1)")
  return helpers.assertEqual(lignes[18], "d8 b10", "journal du coup")
end))
local position_quantite2 = table.concat({
  "10",
  "0000000000",
  "0000000000",
  "0000000000",
  "0000000000",
  "0000200000",
  "0000000000",
  "0020000000",
  "0100000000",
  "0040000000",
  "0000000000",
  "1",
  "",
  "",
  "",
  "",
  "",
  ""
}, "\n")
push(helpers.runTest("prise majoritaire : la dame ne confère aucune priorite", function()
  local d = CheckersModule.def_dames(10)
  helpers.assertEqual(d.importer(position_quantite2), true, "import position")
  d.tap(2, 8)
  helpers.assertTrue(d.tap(4, 6), "1re prise du pion (3,7)")
  helpers.assertTrue(d.tap(6, 4), "2e prise du pion (5,5)")
  local lignes = decouper(d.exporter())
  return helpers.assertEqual(lignes[18], "b3 d5 f7", "rafle de 2 pions imposee malgre la dame")
end))
push(helpers.runTest("nulle : triple repetition de la position", function()
  local s = NullesDames.nouveau_suivi()
  s:ajouter("A", false, nil)
  s:ajouter("B", false, nil)
  s:ajouter("A", false, nil)
  s:ajouter("B", false, nil)
  s:ajouter("A", false, nil)
  helpers.assertEqual(s:nb_repetitions(), 3)
  return helpers.assertEqual(s:raison(), "triple")
end))
push(helpers.runTest("nulle : regle des 25 coups", function()
  local s = NullesDames.nouveau_suivi()
  for i = 1, 24 do
    s:ajouter("k" .. tostring(i), false, nil)
  end
  helpers.assertEqual(s:demi_coups_sans_prise(), 24)
  helpers.assertFalse(s:regle_des_25_coups(), "pas encore 25")
  s:ajouter("k25", false, nil)
  helpers.assertEqual(s:demi_coups_sans_prise(), 25)
  helpers.assertTrue(s:regle_des_25_coups(), "25 coups atteints")
  helpers.assertEqual(s:raison(), "25coups")
  s:ajouter("prise", true, nil)
  helpers.assertEqual(s:demi_coups_sans_prise(), 0)
  return helpers.assertEqual(s:raison(), nil)
end))
push(helpers.runTest("nulle : finales de dames", function()
  local egal
  egal = function(b, n, attendu)
    local r = NullesDames.finale_de_dames({
      blancs = b,
      noirs = n
    })
    return helpers.assertEqual(r, attendu, tostring(b.dames) .. "D+" .. tostring(b.pions) .. "P vs " .. tostring(n.dames) .. "D+" .. tostring(n.pions) .. "P")
  end
  egal({
    dames = 1,
    pions = 0
  }, {
    dames = 1,
    pions = 0
  }, "immediate")
  egal({
    dames = 2,
    pions = 0
  }, {
    dames = 1,
    pions = 0
  }, "immediate")
  egal({
    dames = 1,
    pions = 0
  }, {
    dames = 2,
    pions = 0
  }, "immediate")
  egal({
    dames = 3,
    pions = 0
  }, {
    dames = 1,
    pions = 0
  }, "compte")
  egal({
    dames = 2,
    pions = 1
  }, {
    dames = 1,
    pions = 0
  }, "compte")
  egal({
    dames = 1,
    pions = 2
  }, {
    dames = 1,
    pions = 0
  }, "compte")
  egal({
    dames = 1,
    pions = 1
  }, {
    dames = 1,
    pions = 0
  }, nil)
  return egal({
    dames = 4,
    pions = 0
  }, {
    dames = 1,
    pions = 0
  }, nil)
end))
push(helpers.runTest("nulle : finale compte 16 coups par camp", function()
  local s = NullesDames.nouveau_suivi()
  s:ajouter("Z", true, "compte")
  for i = 1, 31 do
    s:ajouter("Z" .. tostring(i), true, "compte")
  end
  helpers.assertEqual(s:demi_coups_finale(), 32)
  helpers.assertEqual(s:raison(), "finale")
  local s2 = NullesDames.nouveau_suivi()
  s2:ajouter("Z", true, "compte")
  for i = 1, 30 do
    s2:ajouter("Z" .. tostring(i), true, "compte")
  end
  helpers.assertEqual(s2:demi_coups_finale(), 31)
  return helpers.assertEqual(s2:raison(), nil)
end))
push(helpers.runTest("nulle : est_finie/resultat_partie suivent jeu.nulle", function()
  local d = CheckersModule.def_dames(10)
  local position = table.concat({
    "10",
    "0000000000",
    "0000000000",
    "0000000000",
    "0000000000",
    "0000000000",
    "0000000000",
    "0000300000",
    "0000000000",
    "0000004000",
    "0000000000",
    "0",
    "",
    "0",
    "",
    "",
    "",
    ""
  }, "\n")
  helpers.assertEqual(d.importer(position), true, "import")
  helpers.assertTrue(d.est_finie(), "partie finie")
  return helpers.assertEqual(d.resultat_partie(), "1-0", "victoire conservee")
end))
if not helpers.report(results) then
  os.exit(1)
end
return print("All tests passed")
