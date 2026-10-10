local helpers = require("test.helpers")
require("test.faux_koreader")
local CheckersModule = require("board_games_checkers")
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
  "0",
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
if not helpers.report(results) then
  os.exit(1)
end
return print("All tests passed")
