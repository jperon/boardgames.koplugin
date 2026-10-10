local helpers = require("test.helpers")
local Adversaire = require("adversaire")
local Recherche = require("search")
local FauxUIManager = require("test.faux_uimanager")
local Morpion = require("test.jeu_morpion")
local results = { }
local push
push = function(v)
  results[#results + 1] = v
end
local coup_dans
coup_dans = function(coups, c)
  for _index_0 = 1, #coups do
    local x = coups[_index_0]
    if x == c then
      return true
    end
  end
  return false
end
push(helpers.runTest("adversaire : réflexion aboutie (coup légal, rappel unique)", function()
  local adv = Adversaire.nouveau({
    niveau = 1,
    uim = FauxUIManager.new()
  })
  local position = Morpion.nouveau(".........")
  local appels = 0
  local coup = nil
  adv:reflechir(position, function(c)
    appels = appels + 1
    coup = c
  end)
  helpers.assertEqual(adv.uim:pending(), 1, "une tranche planifiée au départ")
  adv.uim:drain()
  helpers.assertEqual(appels, 1, "rappel appelé une seule fois")
  helpers.assertTrue(coup ~= nil, "un coup a été rendu")
  helpers.assertTrue(coup_dans(position:coups(), coup), "coup légal")
  return helpers.assertEqual(adv.uim:pending(), 0, "plus aucune tâche en attente après la fin")
end))
push(helpers.runTest("adversaire : position sans coup -> rappel(nil)", function()
  local adv = Adversaire.nouveau({
    niveau = 1,
    uim = FauxUIManager.new()
  })
  local position = Morpion.nouveau("XXXOO . . .")
  local appels = 0
  adv:reflechir(position, function(c)
    appels = appels + 1
    return helpers.assertEqual(c, nil, "rappel nil sur position finie")
  end)
  adv.uim:drain()
  helpers.assertEqual(appels, 1, "rappel appelé une fois")
  return helpers.assertEqual(adv.uim:pending(), 0, "plus aucune tâche")
end))
push(helpers.runTest("adversaire : annuler puis fermer (idempotent, aucun rappel)", function()
  local uim = FauxUIManager.new()
  local adv = Adversaire.nouveau({
    niveau = 3,
    uim = uim
  })
  local appels = 0
  adv:reflechir(Morpion.nouveau("........."), function(c)
    appels = appels + 1
  end)
  helpers.assertEqual(uim:pending(), 1, "une tranche planifiée")
  adv:annuler()
  helpers.assertEqual(uim:pending(), 0, "tâche déplanifiée par annuler")
  adv.ferme = false
  adv:fermer()
  adv:fermer()
  uim:drain()
  return helpers.assertEqual(appels, 0, "aucun rappel après annuler/fermer")
end))
push(helpers.runTest("adversaire : tranche résiduelle ignorée après fermeture", function()
  local uim = FauxUIManager.new()
  local adv = Adversaire.nouveau({
    niveau = 3,
    uim = uim
  })
  local appels = 0
  adv:reflechir(Morpion.nouveau("........."), function(c)
    appels = appels + 1
  end)
  local tache = table.remove(uim.queue, 1)
  adv:fermer()
  tache.fn()
  uim:drain()
  return helpers.assertEqual(appels, 0, "rappel jamais appelé après fermeture")
end))
push(helpers.runTest("adversaire : coup par tranches == coup bloquant de Recherche", function()
  math.randomseed(7)
  for partie = 1, 30 do
    local position = Morpion.nouveau(".........")
    local uim = FauxUIManager.new()
    local adv = Adversaire.nouveau({
      niveau = 6,
      uim = uim
    })
    local fait = nil
    adv:reflechir(position, function(c)
      fait = c
    end)
    uim:drain()
    local attendu = Recherche.meilleur_coup(Morpion.nouveau("........."), {
      niveau = 6
    })
    helpers.assertEqual(fait, attendu, "partie " .. tostring(partie) .. " : coup " .. tostring(fait) .. " != " .. tostring(attendu))
    helpers.assertTrue(fait ~= nil, "partie " .. tostring(partie) .. " : aucun coup")
  end
end))
if not helpers.report(results) then
  os.exit(1)
end
return print("All tests passed")
