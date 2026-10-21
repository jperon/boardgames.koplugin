local helpers = require("test.helpers")
local Regles = require("bg_regles")
local cles = {
  "othello",
  "checkers",
  "dames",
  "chess",
  "chess960",
  "latrunculorum",
  "rithmomachia",
  "go",
  "traversal"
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
local lat = Regles.texte("latrunculorum")
push(helpers.runTest("latrunculorum : parle du sandwich et de la piece marquee", function()
  helpers.assertTrue(lat:find("sandwich", 1, true) ~= nil, "mentionne le sandwich")
  helpers.assertTrue(lat:find("coincée", 1, true) ~= nil, "mentionne la piece coincée")
  helpers.assertTrue(lat:find("marquée", 1, true) ~= nil, "mentionne la piece marquée")
  helpers.assertTrue(lat:find("au tour suivant que son maître enlève", 1, true) ~= nil, "décrit le retrait au tour suivant du propriétaire")
  helpers.assertTrue(lat:find("tout un tour pour tenter de la sauver", 1, true) ~= nil, "explique que le propriétaire a un tour pour réagir")
  helpers.assertTrue(lat:find("jamais obligé", 1, true) ~= nil, "mentionne l'absence de capture forcee")
  return helpers.assertTrue(lat:find("redevient active", 1, true) ~= nil, "mentionne la liberation")
end))
push(helpers.runTest("latrunculorum : plus de regles abrogees", function()
  local interdits = {
    "Terminer",
    "enchaîn",
    "obligatoire"
  }
  for i = 1, #interdits do
    helpers.assertEqual(lat:find(interdits[i], 1, true), nil, "ne doit pas contenir " .. tostring(interdits[i]))
  end
end))
local texte960 = Regles.texte("chess960")
push(helpers.runTest("chess960 : titre et contenu propres a la variante", function()
  helpers.assertEqual(Regles.titre("chess960"), "Règles du Chess 960")
  local _list_0 = {
    "960",
    "tirées au sort",
    "couleurs opposées",
    "entre les deux tours",
    "miroir",
    "numéro"
  }
  for _index_0 = 1, #_list_0 do
    local mot = _list_0[_index_0]
    helpers.assertTrue(texte960:find(mot, 1, true) ~= nil, "mentionne " .. tostring(mot))
  end
  local _list_1 = {
    "en g",
    "en c",
    "en f ou en d",
    "libres",
    "échec",
    "attaquée"
  }
  for _index_0 = 1, #_list_1 do
    local mot = _list_1[_index_0]
    helpers.assertTrue(texte960:find(mot, 1, true) ~= nil, "regle du roque : " .. tostring(mot))
  end
  helpers.assertTrue(texte960:find("ta propre tour", 1, true) ~= nil, "saisie du roque (roi puis tour)")
  return helpers.assertTrue(texte960:find("règles sont celles des échecs", 1, true) ~= nil, "renvoie aux regles des echecs pour le reste")
end))
local trav = Regles.texte("traversal")
push(helpers.runTest("traversal : texte non vide et titre", function()
  helpers.assertTrue(type(trav) == "string", "texte est une chaine")
  helpers.assertTrue(#trav > 400, "texte > 400 caracteres (" .. tostring(#trav) .. ")")
  return helpers.assertEqual(Regles.titre("traversal"), "Règles de Traversal")
end))
push(helpers.runTest("traversal : nomme les trois pieces", function()
  local _list_0 = {
    "Sentinelle",
    "Explorateur",
    "Avant-garde"
  }
  for _index_0 = 1, #_list_0 do
    local nom = _list_0[_index_0]
    helpers.assertTrue(trav:find(nom, 1, true) ~= nil, "mentionne " .. tostring(nom))
  end
end))
push(helpers.runTest("traversal : cite la limite de 200 coups", function()
  return helpers.assertTrue(trav:find("200", 1, true) ~= nil, "mentionne la limite de 200")
end))
if not helpers.report(results) then
  os.exit(1)
end
return print("All tests passed")
