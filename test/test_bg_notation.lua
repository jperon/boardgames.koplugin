local helpers = require("test.helpers")
local Notation = require("bg_notation")
local results = { }
local push
push = function(v)
  results[#results + 1] = v
end
push(helpers.runTest("nom : blancs en bas (rangée = lignes+1-y)", function()
  helpers.assertEqual(Notation.nom(1, 8, 8, false), "a1")
  helpers.assertEqual(Notation.nom(8, 1, 8, false), "h8")
  helpers.assertEqual(Notation.nom(5, 7, 8, false), "e2")
  return helpers.assertEqual(Notation.nom(10, 1, 10, false), "j10")
end))
push(helpers.runTest("nom : depuis_haut (Othello, rangée = y)", function()
  helpers.assertEqual(Notation.nom(6, 5, 8, true), "f5")
  return helpers.assertEqual(Notation.nom(1, 1, 8, true), "a1")
end))
push(helpers.runTest("case est l'inverse de nom, sur les deux modes", function()
  for _, haut in ipairs({
    false,
    true
  }) do
    for y = 1, 8 do
      for x = 1, 8 do
        local cx, cy = Notation.case(Notation.nom(x, y, 8, haut), 8, 8, haut)
        helpers.assertEqual(cx, x)
        helpers.assertEqual(cy, y)
      end
    end
  end
end))
push(helpers.runTest("case : nom invalide ou hors plateau -> nil", function()
  helpers.assertEqual(Notation.case("z9", 8, 8, false), nil)
  helpers.assertEqual(Notation.case("a0", 8, 8, false), nil)
  helpers.assertEqual(Notation.case("i1", 8, 8, false), nil)
  helpers.assertEqual(Notation.case("", 8, 8, false), nil)
  return helpers.assertEqual(Notation.case("e", 8, 8, false), nil)
end))
push(helpers.runTest("pivoter : rotation 180°, involutive, parité conservée (10x10)", function()
  local c, r = Notation.pivoter(1, 1, 10, 10)
  helpers.assertEqual(c, 10)
  helpers.assertEqual(r, 10)
  for y = 1, 10 do
    for x = 1, 10 do
      local c2, r2 = Notation.pivoter(x, y, 10, 10)
      helpers.assertEqual((x + y) % 2, (c2 + r2) % 2)
      local c3, r3 = Notation.pivoter(c2, r2, 10, 10)
      helpers.assertEqual(c3, x)
      helpers.assertEqual(r3, y)
    end
  end
end))
push(helpers.runTest("joindre / separer : aller-retour, vide", function()
  helpers.assertEqual(Notation.joindre({
    "e2e4",
    "e7e5"
  }), "e2e4|e7e5")
  local l = Notation.separer("c3 e5 g7|d6 f4")
  helpers.assertEqual(#l, 2)
  helpers.assertEqual(l[1], "c3 e5 g7")
  helpers.assertEqual(#Notation.separer(""), 0)
  return helpers.assertEqual(#Notation.separer(nil), 0)
end))
push(helpers.runTest("ligne_dernier_coup : libellé commun, nil sans coup", function()
  helpers.assertEqual(Notation.ligne_dernier_coup("blancs e2e4"), "Dernier coup : blancs e2e4")
  helpers.assertEqual(Notation.ligne_dernier_coup("noirs passe"), "Dernier coup : noirs passe")
  helpers.assertEqual(Notation.ligne_dernier_coup(nil), nil)
  return helpers.assertEqual(Notation.ligne_dernier_coup(""), nil)
end))
if not helpers.report(results) then
  os.exit(1)
end
return print("All tests passed")
