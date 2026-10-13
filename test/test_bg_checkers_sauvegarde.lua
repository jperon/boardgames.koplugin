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
push(helpers.runTest("export : piece active, parcours et journal en fin de fichier", function()
  local d = CheckersModule.def_dames(8)
  local lignes = decouper(d.exporter())
  helpers.assertEqual(#lignes, 15, "taille + 8 rangees + 6 lignes d'etat")
  helpers.assertEqual(lignes[11], "", "selection vide")
  helpers.assertEqual(lignes[12], "0", "aucun vainqueur")
  helpers.assertEqual(lignes[13], "", "piece active vide")
  helpers.assertEqual(lignes[14], "", "parcours vide")
  d.tap(1, 6)
  d.tap(2, 5)
  lignes = decouper(d.exporter())
  return helpers.assertEqual(lignes[15], concat(d.coups(), "|"), "le journal occupe la derniere ligne")
end))
push(helpers.runTest("import : un fichier d'un format antérieur (sans journal) est refuse", function()
  local d = CheckersModule.def_dames(8)
  local lignes = decouper(d.exporter())
  local court = { }
  for i = 1, 14 do
    court[i] = lignes[i]
  end
  helpers.assertFalse(d.importer(table.concat(court, "\n")), "format incomplet refuse")
  return helpers.assertEqual(d.exporter(), table.concat(lignes, "\n"), "etat inchange")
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
if not helpers.report(results) then
  os.exit(1)
end
return print("All tests passed")
