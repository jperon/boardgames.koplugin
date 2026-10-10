local helpers = require("test.helpers")
local Uci = require("uci")
local AdversaireUci = require("adversaire_uci")
local FauxMoteur = require("test.faux_moteur")
local FauxUIManager = require("test.faux_uimanager")
local results = { }
local push
push = function(v)
  results[#results + 1] = v
end
local derniere
derniere = function(m)
  return m.envoyees[#m.envoyees]
end
local nouveau
nouveau = function(opts)
  if opts == nil then
    opts = { }
  end
  local m = FauxMoteur.nouveau(opts.faux or { })
  local um = FauxUIManager.nouveau()
  local adv = AdversaireUci.nouveau({
    niveau = opts.niveau or 5,
    uimanager = um,
    transport = m,
    max_sondages = opts.max_sondages
  })
  return {
    m,
    um,
    adv
  }
end
push(helpers.runTest("démarrage : poignée de main et niveau appliqué", function()
  local m, um, adv
  do
    local _obj_0 = nouveau()
    m, um, adv = _obj_0[1], _obj_0[2], _obj_0[3]
  end
  local ok, err = adv:demarrer()
  helpers.assertTrue(ok, "demarrer doit réussir : " .. tostring(err))
  helpers.assertTrue(adv:disponible(), "le contrôleur doit être prêt")
  helpers.assertTrue(adv.uci.uciok, "uciok reçu")
  helpers.assertEqual(derniere(m), "setoption name Skill Level value 8")
  adv:demarrer()
  return helpers.assertEqual(derniere(m), "setoption name Skill Level value 8")
end))
push(helpers.runTest("reflechir : position + go, rappel une seule fois", function()
  local m, um, adv
  do
    local _obj_0 = nouveau()
    m, um, adv = _obj_0[1], _obj_0[2], _obj_0[3]
  end
  adv:demarrer()
  local coups = { }
  adv:reflechir({
    coups_uci = {
      "e2e4",
      "e7e5"
    }
  }, function(c)
    coups[#coups + 1] = c
  end)
  helpers.assertEqual(derniere(m), "go movetime 500")
  local n = um:avancer()
  helpers.assertEqual(n, 1, "un seul sondage planifié")
  helpers.assertEqual(#coups, 1, "le rappel est appelé exactement une fois")
  helpers.assertEqual(coups[1], "e2e4")
  local trouve = false
  local _list_0 = m.envoyees
  for _index_0 = 1, #_list_0 do
    local l = _list_0[_index_0]
    if l == "position startpos moves e2e4 e7e5" then
      trouve = true
    end
  end
  return helpers.assertTrue(trouve, "position startpos moves ... doit être envoyée")
end))
push(helpers.runTest("reflechir : fen transmise si fournie", function()
  local m, um, adv
  do
    local _obj_0 = nouveau()
    m, um, adv = _obj_0[1], _obj_0[2], _obj_0[3]
  end
  adv:demarrer()
  adv:reflechir({
    coups_uci = { },
    fen = "8/8/8/8/8/8/8/8 w - - 0 1"
  }, function() end)
  local trouve = false
  local _list_0 = m.envoyees
  for _index_0 = 1, #_list_0 do
    local l = _list_0[_index_0]
    if l == "position fen 8/8/8/8/8/8/8/8 w - - 0 1" then
      trouve = true
    end
  end
  return helpers.assertTrue(trouve, "position fen ... doit être envoyée")
end))
push(helpers.runTest("annuler! : aucun rappel, tâches déplanifiées", function()
  local m, um, adv
  do
    local _obj_0 = nouveau()
    m, um, adv = _obj_0[1], _obj_0[2], _obj_0[3]
  end
  adv:demarrer()
  local coups = { }
  adv:reflechir({
    coups_uci = { }
  }, function(c)
    coups[#coups + 1] = c
  end)
  adv:annuler()
  helpers.assertEqual(#um.planifies, 0, "aucune tâche ne doit rester planifiée")
  um:avancer()
  return helpers.assertEqual(#coups, 0, "annuler! ne doit pas appeler le rappel")
end))
push(helpers.runTest("aucune réponse : rappel(nil) après max_sondages", function()
  local m, um, adv
  do
    local _obj_0 = nouveau({
      faux = {
        meilleur_coup = "(none)"
      },
      max_sondages = 3
    })
    m, um, adv = _obj_0[1], _obj_0[2], _obj_0[3]
  end
  adv:demarrer()
  local appels = 0
  local valeur = "jamais"
  adv:reflechir({
    coups_uci = { }
  }, function(c)
    appels = appels + 1
    valeur = c
  end)
  um:avancer()
  helpers.assertEqual(appels, 1, "le rappel est appelé une fois")
  return helpers.assertEqual(valeur, nil, "coup nil en l'absence de réponse")
end))
push(helpers.runTest("fermer! : quit, transport fermé, idempotent", function()
  local m, um, adv
  do
    local _obj_0 = nouveau()
    m, um, adv = _obj_0[1], _obj_0[2], _obj_0[3]
  end
  adv:demarrer()
  adv:reflechir({
    coups_uci = { }
  }, function() end)
  adv:fermer()
  helpers.assertTrue(m.ferme, "le transport doit être fermé")
  helpers.assertFalse(adv:disponible(), "plus prêt après fermeture")
  helpers.assertEqual(#um.planifies, 0, "aucune tâche après fermeture")
  adv:fermer()
  return helpers.assertTrue(m.ferme)
end))
push(helpers.runTest("sans binaire : demarrer échoue proprement", function()
  local um = FauxUIManager.nouveau()
  local adv = AdversaireUci.nouveau({
    niveau = 3,
    uimanager = um
  })
  if adv.chemin then
    print("(binaire Stockfish trouvé dans le dépôt : test sauté)")
    return 
  end
  local ok, err = adv:demarrer()
  helpers.assertFalse(ok)
  helpers.assertTrue(err, "un message doit expliquer l'absence de moteur")
  return helpers.assertFalse(adv:disponible())
end))
if not helpers.report(results) then
  os.exit(1)
end
return print("All tests passed")
