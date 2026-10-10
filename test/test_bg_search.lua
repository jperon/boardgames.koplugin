local helpers = require("test.helpers")
local Recherche = require("bg_search")
local Morpion = require("test.jeu_morpion")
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
if not helpers.report(results) then
  os.exit(1)
end
return print("All tests passed")
