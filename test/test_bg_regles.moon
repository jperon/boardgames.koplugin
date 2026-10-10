-- test/test_bg_regles.moon
-- Tests purs de bg_regles : presence des six textes, bornes de taille,
-- lignes courtes, pas de markdown, titre non vide, cle inconnue -> nil.
helpers = require "test.helpers"
Regles = require "bg_regles"

cles = { "othello", "checkers", "dames", "chess", "latrunculorum", "rithmomachia" }

results = {}
push = (v) -> results[#results + 1] = v

push helpers.runTest "cle inconnue : texte et titre nil", ->
  helpers.assertEqual Regles.texte("inconnu"), nil
  helpers.assertEqual Regles.titre("inconnu"), nil
  helpers.assertEqual Regles.texte("Othello"), nil

for nom in *cles
  push helpers.runTest "#{nom} : texte non vide, bornes de taille", ->
    t = Regles.texte nom
    helpers.assertTrue type(t) == "string", "texte est une chaine"
    helpers.assertTrue #t > 400, "texte > 400 caracteres (#{#t})"
    helpers.assertTrue #t < 2500, "texte < 2500 caracteres (#{#t})"

  push helpers.runTest "#{nom} : titre non vide", ->
    ti = Regles.titre nom
    helpers.assertTrue type(ti) == "string", "titre est une chaine"
    helpers.assertTrue #ti > 0, "titre non vide"

  push helpers.runTest "#{nom} : lignes <= 200 caracteres, pas de markdown", ->
    t = Regles.texte nom
    for ligne in t\gmatch "[^\n]*"
      helpers.assertTrue #ligne <= 200, "ligne trop longue (#{#ligne}) : #{ligne}"
    helpers.assertEqual t\find("*", 1, true), nil, "pas de * (markdown)"
    helpers.assertEqual t\find("#", 1, true), nil, "pas de # (markdown)"

os.exit 1 if not helpers.report results
print "All tests passed"
