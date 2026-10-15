-- test/test_bg_regles.moon
-- Tests purs de bg_regles : presence des sept textes, bornes de taille,
-- lignes courtes, pas de markdown, titre non vide, cle inconnue -> nil.
helpers = require "test.helpers"
Regles = require "bg_regles"

cles = { "othello", "checkers", "dames", "chess", "latrunculorum", "rithmomachia", "go" }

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

-- Latrunculorum : le texte doit decrire les VRAIES regles (decision de
-- l'utilisateur du 2026-10-11) : ni capture par saut, ni enchainement de
-- sauts, ni capture forcee, ni bouton "Terminer".
lat = Regles.texte "latrunculorum"

push helpers.runTest "latrunculorum : parle du sandwich et de la piece marquee", ->
  helpers.assertTrue lat\find("sandwich", 1, true) != nil, "mentionne le sandwich"
  helpers.assertTrue lat\find("coincée", 1, true) != nil, "mentionne la piece coincée"
  helpers.assertTrue lat\find("marquée", 1, true) != nil, "mentionne la piece marquée"
  helpers.assertTrue lat\find("au tour suivant que son maître enlève", 1, true) != nil,
    "décrit le retrait au tour suivant du propriétaire"
  helpers.assertTrue lat\find("tout un tour pour tenter de la sauver", 1, true) != nil,
    "explique que le propriétaire a un tour pour réagir"
  helpers.assertTrue lat\find("jamais obligé", 1, true) != nil, "mentionne l'absence de capture forcee"
  helpers.assertTrue lat\find("redevient active", 1, true) != nil, "mentionne la liberation"

push helpers.runTest "latrunculorum : plus de regles abrogees", ->
  interdits = {"Terminer", "enchaîn", "obligatoire"}
  for i = 1, #interdits
    helpers.assertEqual lat\find(interdits[i], 1, true), nil, "ne doit pas contenir #{interdits[i]}"

os.exit 1 if not helpers.report results
print "All tests passed"
