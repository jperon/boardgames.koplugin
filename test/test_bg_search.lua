local helpers = require("test.helpers")
local Recherche = require("bg_search")
local Morpion = require("test.jeu_morpion")
local CheckersEngine = require("bg_checkers")
local AiCheckers = require("ai_checkers")
local results = { }
local push
push = function(v)
  results[#results + 1] = v
end
push(helpers.runTest("morpion : prend la victoire en un coup", function()
  local j = Morpion.nouveau("XX.OO....")
  return helpers.assertEqual(Recherche.meilleur_coup(j, {
    profondeur = 4,
    temps = 5000
  }), 3)
end))
push(helpers.runTest("morpion : bloque la menace adverse", function()
  local j = Morpion.nouveau("OO.X..X..")
  return helpers.assertEqual(Recherche.meilleur_coup(j, {
    profondeur = 4,
    temps = 5000
  }), 3)
end))
push(helpers.runTest("morpion : partie vide = nulle (score 0 à pleine profondeur)", function()
  local j = Morpion.nouveau(".........")
  local r = Recherche.nouveau(j, {
    profondeur = 9,
    temps = 60000
  })
  local fini = false
  while not fini do
    fini = r:avancer(50)
  end
  return helpers.assertEqual(r.score, 0)
end))
push(helpers.runTest("partie terminée : aucun coup, pas d'erreur", function()
  local j = Morpion.nouveau("XXXOO....")
  return helpers.assertEqual(Recherche.meilleur_coup(j, {
    profondeur = 4,
    temps = 1000
  }), nil)
end))
push(helpers.runTest("tranches : avancer rend la main avant la fin puis termine", function()
  local j = Morpion.nouveau(".........")
  local r = Recherche.nouveau(j, {
    profondeur = 9,
    temps = 60000
  })
  local fini = r:avancer(1)
  helpers.assertFalse(fini, "doit rendre la main après 1 ms")
  while not fini do
    fini = r:avancer(50)
  end
end))
push(helpers.runTest("niveau 1 : coup toujours légal malgré le bruit", function()
  math.randomseed(7)
  for _ = 1, 50 do
    local j = Morpion.nouveau("X...O....")
    local c = Recherche.meilleur_coup(j, {
      niveau = 1
    })
    helpers.assertEqual(j.c[c], 0, "coup illégal " .. tostring(c))
  end
end))
push(helpers.runTest("niveaux 9 et 10 plafonnés à 2000/3000 ms", function()
  helpers.assertEqual(Recherche.NIVEAUX[9].temps, 2000, "niveau 9")
  return helpers.assertEqual(Recherche.NIVEAUX[10].temps, 3000, "niveau 10")
end))
push(helpers.runTest("horloge factice : un budget nul borne la recherche", function()
  local n = 0
  local horloge
  horloge = function()
    n = n + 1
    return n * 10
  end
  local j = Morpion.nouveau(".........")
  local r = Recherche.nouveau(j, {
    profondeur = 64,
    temps = 0,
    horloge = horloge
  })
  local fini = false
  local garde = 0
  while not fini and garde < 1000 do
    fini = r:avancer(1000)
    garde = garde + 1
  end
  helpers.assertTrue(fini, "la recherche doit finir")
  helpers.assertTrue(r.debut ~= nil, "le début a été mesuré par l'horloge")
  return helpers.assertTrue(n < 200, "budget nul : arrêt rapide (n=" .. tostring(n) .. ")")
end))
push(helpers.runTest("horloge murale : l'échéance borne le temps réel", function()
  local horloge
  horloge = function()
    return os.clock() * 1000
  end
  local eng = CheckersEngine({
    board_size = 10
  })
  local ai = AiCheckers.depuis_jeu(eng)
  local r = Recherche.nouveau(ai, {
    profondeur = 64,
    temps = 100,
    horloge = horloge
  })
  local t0 = horloge()
  local fini = false
  while not fini do
    fini = r:avancer(10)
  end
  local ecoule = horloge() - t0
  return helpers.assertTrue(ecoule <= 100 + 100, "temps réel " .. tostring(ecoule) .. " ms <= budget + marge")
end))
if not helpers.report(results) then
  os.exit(1)
end
return print("All tests passed")
