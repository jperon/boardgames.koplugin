helpers = require "test.helpers"
Notation = require "bg_notation"
results = {}
push = (v) -> results[#results + 1] = v

push helpers.runTest "nom : blancs en bas (rangée = lignes+1-y)", ->
  helpers.assertEqual Notation.nom(1, 8, 8, false), "a1"
  helpers.assertEqual Notation.nom(8, 1, 8, false), "h8"
  helpers.assertEqual Notation.nom(5, 7, 8, false), "e2"
  helpers.assertEqual Notation.nom(10, 1, 10, false), "j10"

push helpers.runTest "nom : depuis_haut (Othello, rangée = y)", ->
  helpers.assertEqual Notation.nom(6, 5, 8, true), "f5"
  helpers.assertEqual Notation.nom(1, 1, 8, true), "a1"

push helpers.runTest "case est l'inverse de nom, sur les deux modes", ->
  for _, haut in ipairs {false, true}
    for y = 1, 8
      for x = 1, 8
        cx, cy = Notation.case Notation.nom(x, y, 8, haut), 8, 8, haut
        helpers.assertEqual cx, x
        helpers.assertEqual cy, y

push helpers.runTest "case : nom invalide ou hors plateau -> nil", ->
  helpers.assertEqual Notation.case("z9", 8, 8, false), nil
  helpers.assertEqual Notation.case("a0", 8, 8, false), nil
  helpers.assertEqual Notation.case("i1", 8, 8, false), nil
  helpers.assertEqual Notation.case("", 8, 8, false), nil
  helpers.assertEqual Notation.case("e", 8, 8, false), nil

push helpers.runTest "pivoter : rotation 180°, involutive, parité conservée (10x10)", ->
  c, r = Notation.pivoter 1, 1, 10, 10
  helpers.assertEqual c, 10
  helpers.assertEqual r, 10
  for y = 1, 10
    for x = 1, 10
      c2, r2 = Notation.pivoter x, y, 10, 10
      helpers.assertEqual (x + y) % 2, (c2 + r2) % 2
      c3, r3 = Notation.pivoter c2, r2, 10, 10
      helpers.assertEqual c3, x
      helpers.assertEqual r3, y

push helpers.runTest "joindre / separer : aller-retour, vide", ->
  helpers.assertEqual Notation.joindre({"e2e4", "e7e5"}), "e2e4|e7e5"
  l = Notation.separer "c3 e5 g7|d6 f4"
  helpers.assertEqual #l, 2
  helpers.assertEqual l[1], "c3 e5 g7"
  helpers.assertEqual #Notation.separer(""), 0
  helpers.assertEqual #Notation.separer(nil), 0

push helpers.runTest "ligne_dernier_coup : libellé commun, nil sans coup", ->
  helpers.assertEqual Notation.ligne_dernier_coup("blancs e2e4"), "Dernier coup : blancs e2e4"
  helpers.assertEqual Notation.ligne_dernier_coup("noirs passe"), "Dernier coup : noirs passe"
  helpers.assertEqual Notation.ligne_dernier_coup(nil), nil
  helpers.assertEqual Notation.ligne_dernier_coup(""), nil

os.exit 1 if not helpers.report results
print "All tests passed"