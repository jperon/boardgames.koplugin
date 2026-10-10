-- test/test_bg_historique.moon
-- Tests purs de bg_historique : pile d'instantanés, borne 300, pousser /
-- annuler! / peut_annuler! / vider!.
helpers = require "test.helpers"
Historique = require("bg_historique").Historique

results = {}
push = (v) -> results[#results + 1] = v

push helpers.runTest "neuf : vide, ne peut pas annuler", ->
  h = Historique.nouveau!
  helpers.assertFalse h\peut_annuler!
  helpers.assertEqual h\annuler!, nil
  helpers.assertEqual h\taille!, 0

push helpers.runTest "pousser puis annuler! renvoie le dernier instantané (LIFO)", ->
  h = Historique.nouveau!
  h\pousser "a"
  h\pousser "b"
  h\pousser "c"
  helpers.assertTrue h\peut_annuler!
  helpers.assertEqual h\taille!, 3
  helpers.assertEqual h\annuler!, "c"
  helpers.assertEqual h\annuler!, "b"
  helpers.assertEqual h\annuler!, "a"
  helpers.assertFalse h\peut_annuler!
  helpers.assertEqual h\annuler!, nil

push helpers.runTest "vider! efface tout", ->
  h = Historique.nouveau!
  h\pousser "a"
  h\pousser "b"
  helpers.assertTrue h\peut_annuler!
  h\vider!
  helpers.assertFalse h\peut_annuler!
  helpers.assertEqual h\taille!, 0

push helpers.runTest "borne : les plus anciens sont éliminés (300)", ->
  h = Historique.nouveau!
  for i = 1, 305
    h\pousser "i#{i}"
  helpers.assertEqual h\taille!, 300, "borne respectée"
  -- Le plus ancien conservé est i6 (i1..i5 éliminés).
  premiers = {}
  -- On dépile tout pour vérifier le contenu conservé.
  while h\peut_annuler!
    premiers[#premiers + 1] = h\annuler!
  helpers.assertEqual #premiers, 300
  helpers.assertEqual premiers[#premiers], "i6", "plus ancien conservé"
  helpers.assertEqual premiers[1], "i305", "plus récent en tête"

push helpers.runTest "borne personnalisée", ->
  h = Historique.nouveau 2
  h\pousser "a"
  h\pousser "b"
  h\pousser "c"
  helpers.assertEqual h\taille!, 2
  helpers.assertEqual h\annuler!, "c"
  helpers.assertEqual h\annuler!, "b"
  helpers.assertEqual h\annuler!, nil

os.exit 1 if not helpers.report results
print "All tests passed"