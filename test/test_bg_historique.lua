local helpers = require("test.helpers")
local Historique = require("bg_historique").Historique
local results = { }
local push
push = function(v)
  results[#results + 1] = v
end
push(helpers.runTest("neuf : vide, ne peut pas annuler", function()
  local h = Historique.nouveau()
  helpers.assertFalse(h:peut_annuler())
  helpers.assertEqual(h:annuler(), nil)
  return helpers.assertEqual(h:taille(), 0)
end))
push(helpers.runTest("pousser puis annuler! renvoie le dernier instantané (LIFO)", function()
  local h = Historique.nouveau()
  h:pousser("a")
  h:pousser("b")
  h:pousser("c")
  helpers.assertTrue(h:peut_annuler())
  helpers.assertEqual(h:taille(), 3)
  helpers.assertEqual(h:annuler(), "c")
  helpers.assertEqual(h:annuler(), "b")
  helpers.assertEqual(h:annuler(), "a")
  helpers.assertFalse(h:peut_annuler())
  return helpers.assertEqual(h:annuler(), nil)
end))
push(helpers.runTest("vider! efface tout", function()
  local h = Historique.nouveau()
  h:pousser("a")
  h:pousser("b")
  helpers.assertTrue(h:peut_annuler())
  h:vider()
  helpers.assertFalse(h:peut_annuler())
  return helpers.assertEqual(h:taille(), 0)
end))
push(helpers.runTest("borne : les plus anciens sont éliminés (300)", function()
  local h = Historique.nouveau()
  for i = 1, 305 do
    h:pousser("i" .. tostring(i))
  end
  helpers.assertEqual(h:taille(), 300, "borne respectée")
  local premiers = { }
  while h:peut_annuler() do
    premiers[#premiers + 1] = h:annuler()
  end
  helpers.assertEqual(#premiers, 300)
  helpers.assertEqual(premiers[#premiers], "i6", "plus ancien conservé")
  return helpers.assertEqual(premiers[1], "i305", "plus récent en tête")
end))
push(helpers.runTest("borne personnalisée", function()
  local h = Historique.nouveau(2)
  h:pousser("a")
  h:pousser("b")
  h:pousser("c")
  helpers.assertEqual(h:taille(), 2)
  helpers.assertEqual(h:annuler(), "c")
  helpers.assertEqual(h:annuler(), "b")
  return helpers.assertEqual(h:annuler(), nil)
end))
if not helpers.report(results) then
  os.exit(1)
end
return print("All tests passed")
