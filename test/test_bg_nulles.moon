-- test/test_bg_nulles.moon
-- Tests purs de bg_nulles : matériel insuffisant (roi seul, roi + fou,
-- roi + cavalier, fous d'une même couleur de case, et contre-exemples),
-- suivi des répétitions (triple) et règle des cinquante coups.
helpers = require "test.helpers"
Nulles = require("bg_nulles").Nulles

results = {}
push = (v) -> results[#results + 1] = v

-- Fabrique une pièce : {type, couleur, case_couleur}.
piece = (type, couleur, case_couleur) -> {type: type, couleur: couleur, case_couleur: case_couleur}

roi_blanc = piece "K", 1, 0
roi_noir = piece "K", 2, 0

push helpers.runTest "roi seul contre roi : matériel insuffisant", ->
  pieces = {roi_blanc, roi_noir}
  helpers.assertTrue Nulles.materiel_insuffisant pieces, "K vs K doit être nul"

push helpers.runTest "roi + fou contre roi : matériel insuffisant", ->
  pieces = {roi_blanc, roi_noir, piece("B", 1, 0)}
  helpers.assertTrue Nulles.materiel_insuffisant pieces, "K+B vs K doit être nul"

push helpers.runTest "roi + cavalier contre roi : matériel insuffisant", ->
  pieces = {roi_blanc, roi_noir, piece("N", 1, 1)}
  helpers.assertTrue Nulles.materiel_insuffisant pieces, "K+N vs K doit être nul"

push helpers.runTest "fous de même couleur de case (les deux camps) : nul", ->
  pieces = {roi_blanc, roi_noir, piece("B", 1, 0), piece("B", 2, 0)}
  helpers.assertTrue Nulles.materiel_insuffisant pieces,
    "K+B vs K+B, fous sur la même couleur de case : nul"

push helpers.runTest "deux fous blancs de même couleur de case contre roi : nul", ->
  pieces = {roi_blanc, roi_noir, piece("B", 1, 1), piece("B", 1, 1)}
  helpers.assertTrue Nulles.materiel_insuffisant pieces,
    "fous de même couleur de case : nul"

push helpers.runTest "fous de couleurs de case opposées : PAS nul", ->
  pieces = {roi_blanc, roi_noir, piece("B", 1, 0), piece("B", 2, 1)}
  helpers.assertFalse Nulles.materiel_insuffisant pieces,
    "fous sur des couleurs de case opposées : pas une nulle matérielle"

push helpers.runTest "roi + tour contre roi : PAS nul", ->
  pieces = {roi_blanc, roi_noir, piece("R", 1, 0)}
  helpers.assertFalse Nulles.materiel_insuffisant pieces

push helpers.runTest "roi + pion contre roi : PAS nul", ->
  pieces = {roi_blanc, roi_noir, piece("P", 1, 0)}
  helpers.assertFalse Nulles.materiel_insuffisant pieces

push helpers.runTest "roi + deux cavaliers contre roi : PAS nul", ->
  pieces = {roi_blanc, roi_noir, piece("N", 1, 0), piece("N", 1, 1)}
  helpers.assertFalse Nulles.materiel_insuffisant pieces

push helpers.runTest "roi + dame contre roi : PAS nul", ->
  pieces = {roi_blanc, roi_noir, piece("Q", 1, 0)}
  helpers.assertFalse Nulles.materiel_insuffisant pieces

push helpers.runTest "roi + fou + cavalier contre roi : PAS nul", ->
  pieces = {roi_blanc, roi_noir, piece("B", 1, 0), piece("N", 1, 1)}
  helpers.assertFalse Nulles.materiel_insuffisant pieces

-- =========================================================================
-- Règle des cinquante coups
-- =========================================================================
push helpers.runTest "cinquante coups : 99 demi-coups sans prise, ce n'est pas encore nul", ->
  suivi = Nulles.nouveau_suivi!
  suivi\ajouter "dep", false
  for i = 1, 99
    suivi\ajouter "p#{i}", false
  helpers.assertEqual suivi\demi_coups_sans_prise!, 99, "99 demi-coups sans prise"
  helpers.assertFalse suivi\cinquante_coups!, "99 < 100 : pas nul"

push helpers.runTest "cinquante coups : 100 demi-coups sans prise, c'est nul", ->
  suivi = Nulles.nouveau_suivi!
  suivi\ajouter "dep", false
  for i = 1, 100
    suivi\ajouter "p#{i}", false
  helpers.assertEqual suivi\demi_coups_sans_prise!, 100, "100 demi-coups sans prise"
  helpers.assertTrue suivi\cinquante_coups!, "100 >= 100 : nul"

push helpers.runTest "cinquante coups : une prise remet le compteur à zéro", ->
  suivi = Nulles.nouveau_suivi!
  suivi\ajouter "dep", false
  for i = 1, 59
    suivi\ajouter "p#{i}", false
  helpers.assertEqual suivi\demi_coups_sans_prise!, 59
  helpers.assertFalse suivi\cinquante_coups!, "encore 41 demi-coups de marge"
  suivi\ajouter "prise", true
  helpers.assertEqual suivi\demi_coups_sans_prise!, 0, "prise : compteur remis à zéro"
  helpers.assertFalse suivi\cinquante_coups!, "compteur à zéro après une prise"
  for i = 1, 99
    suivi\ajouter "q#{i}", false
  helpers.assertFalse suivi\cinquante_coups!, "99 demi-coups depuis la prise"
  suivi\ajouter "q100", false
  helpers.assertTrue suivi\cinquante_coups!, "100 demi-coups depuis la prise"

-- =========================================================================
-- Répétitions
-- =========================================================================
push helpers.runTest "répétitions : deux occurrences, ce n'est pas encore nul", ->
  suivi = Nulles.nouveau_suivi!
  suivi\ajouter "A", false
  suivi\ajouter "B", false
  suivi\ajouter "A", false
  helpers.assertEqual suivi\nb_repetitions!, 2
  helpers.assertFalse suivi\triple_repetition!, "2 répétitions : pas nul"

push helpers.runTest "répétitions : triple après A B A B A B A B A", ->
  suivi = Nulles.nouveau_suivi!
  suivi\ajouter "A", false
  for i = 1, 8
    suivi\ajouter (if i % 2 == 1 then "B" else "A"), false
  helpers.assertEqual suivi\nb_repetitions!, 5, "A apparaît 5 fois"
  helpers.assertTrue suivi\triple_repetition!, "3 occurrences ou plus : nul"

push helpers.runTest "répétitions : une prise efface l'historique", ->
  suivi = Nulles.nouveau_suivi!
  suivi\ajouter "A", false
  suivi\ajouter "B", false
  suivi\ajouter "A", false
  helpers.assertEqual suivi\nb_repetitions!, 2
  suivi\ajouter "A-prise", true
  helpers.assertEqual suivi\nb_repetitions!, 1, "historique vidé puis clé courante ajoutée"
  helpers.assertFalse suivi\triple_repetition!
  suivi\ajouter "C", false
  suivi\ajouter "D", false
  helpers.assertEqual suivi\nb_repetitions!, 1, "une seule occurrence de chaque clé depuis la prise"
  helpers.assertFalse suivi\triple_repetition!

os.exit 1 if not helpers.report results
print "All tests passed"
