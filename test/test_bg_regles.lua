local helpers = require("test.helpers")
local Regles = require("bg_regles")
local cles = {
  "othello",
  "checkers",
  "dames",
  "chess",
  "latrunculorum",
  "rithmomachia"
}
local results = { }
local push
push = function(v)
  results[#results + 1] = v
end
push(helpers.runTest("cle inconnue : texte et titre nil", function()
  helpers.assertEqual(Regles.texte("inconnu"), nil)
  helpers.assertEqual(Regles.titre("inconnu"), nil)
  return helpers.assertEqual(Regles.texte("Othello"), nil)
end))
for _index_0 = 1, #cles do
  local nom = cles[_index_0]
  push(helpers.runTest(tostring(nom) .. " : texte non vide, bornes de taille", function()
    local t = Regles.texte(nom)
    helpers.assertTrue(type(t) == "string", "texte est une chaine")
    helpers.assertTrue(#t > 400, "texte > 400 caracteres (" .. tostring(#t) .. ")")
    return helpers.assertTrue(#t < 2500, "texte < 2500 caracteres (" .. tostring(#t) .. ")")
  end))
  push(helpers.runTest(tostring(nom) .. " : titre non vide", function()
    local ti = Regles.titre(nom)
    helpers.assertTrue(type(ti) == "string", "titre est une chaine")
    return helpers.assertTrue(#ti > 0, "titre non vide")
  end))
  push(helpers.runTest(tostring(nom) .. " : lignes <= 200 caracteres, pas de markdown", function()
    local t = Regles.texte(nom)
    for ligne in t:gmatch("[^\n]*") do
      helpers.assertTrue(#ligne <= 200, "ligne trop longue (" .. tostring(#ligne) .. ") : " .. tostring(ligne))
    end
    helpers.assertEqual(t:find("*", 1, true), nil, "pas de * (markdown)")
    return helpers.assertEqual(t:find("#", 1, true), nil, "pas de # (markdown)")
  end))
end
if not helpers.report(results) then
  os.exit(1)
end
return print("All tests passed")
