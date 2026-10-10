-- test/test_bg_checkers_sauvegarde.moon
-- Import/export des sauvegardes de Dames/Checkers. L'export contient des
-- lignes vides significatives (sélection vide, pièce active vide). L'ancien
-- découpage `[^\n]+` les supprimait, décalait les indices et faisait planter
-- l'ouverture d'une partie finie (get_piece avec y = nil).
helpers = require "test.helpers"
require "test.faux_koreader"
CheckersModule = require "board_games_checkers"

results = {}
push = (v) -> results[#results + 1] = v

-- Même découpage que l'importeur (lignes vides conservées).
decouper = (s) ->
  [l for l in (s .. "\n")\gmatch "([^\n]*)\n"]

-- Sauvegarde 10x10 terminée (vainqueur 1), sélection vide, pièce active vide.
-- C'est exactement le fichier dames.sav qui faisait planter l'ouverture.
SAUV_10 = table.concat {
  "10"
  "0000000000"
  "0000000000"
  "0000000003"
  "1000000000"
  "0101000000"
  "1000000000"
  "0000000000"
  "0000000000"
  "0000010000"
  "0000000000"
  "2"
  ""
  "1"
  "0"
  ""
}, "\n"

push helpers.runTest "import 10x10 finie (vainqueur 1) : pas d'erreur, winner 1", ->
  d = CheckersModule.def_dames 10
  helpers.assertEqual d.importer(SAUV_10), true, "import réussi"
  helpers.assertTrue d.est_finie!, "partie déclarée finie"
  lignes = decouper d.exporter!
  helpers.assertEqual lignes[14], "1", "vainqueur conservé"

push helpers.runTest "import : chaîne vide refusée", ->
  d = CheckersModule.def_dames 8
  helpers.assertFalse d.importer(""), "chaîne vide -> false"
  helpers.assertFalse d.importer(nil), "nil -> false"

push helpers.runTest "aller-retour export/import/export 8x8 (selection vide)", ->
  d = CheckersModule.def_dames 8
  s1 = d.exporter!
  helpers.assertEqual d.importer(s1), true, "import"
  helpers.assertEqual d.exporter!, s1, "export stable"

push helpers.runTest "aller-retour export/import/export 10x10 (selection vide)", ->
  d = CheckersModule.def_dames 10
  s1 = d.exporter!
  helpers.assertEqual d.importer(s1), true, "import"
  helpers.assertEqual d.exporter!, s1, "export stable"

push helpers.runTest "aller-retour avec une piece selectionnee (8x8)", ->
  d = CheckersModule.def_dames 8
  d.tap 1, 6
  s1 = d.exporter!
  lignes = decouper s1
  helpers.assertEqual lignes[11], "1,6", "selection exportée"
  helpers.assertEqual d.importer(s1), true, "import"
  helpers.assertEqual d.exporter!, s1, "export stable"

os.exit 1 if not helpers.report results
print "All tests passed"
