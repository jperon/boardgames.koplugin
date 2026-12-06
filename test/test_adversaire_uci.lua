local helpers = require("test.helpers")
local Uci = require("bg_uci")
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
    max_sondages = opts.max_sondages,
    horloge = opts.horloge,
    delai_min = opts.delai_min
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
    local _obj_0 = nouveau({
      delai_min = 0
    })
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
push(helpers.runTest("planifier : intervalle en SECONDES (<= 0.1)", function()
  local m, um, adv
  do
    local _obj_0 = nouveau()
    m, um, adv = _obj_0[1], _obj_0[2], _obj_0[3]
  end
  adv:demarrer()
  adv:reflechir({
    coups_uci = { }
  }, function() end)
  helpers.assertEqual(#um.planifies, 1, "un sondage planifié")
  local delai = um.planifies[1].delai
  return helpers.assertTrue(delai <= 0.1, "délai en secondes attendu (<= 0.1), obtenu " .. tostring(delai))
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
push(helpers.runTest("intégration réelle Stockfish (SF_STOCKFISH)", function()
  local chemin = os.getenv("SF_STOCKFISH")
  if not (chemin) then
    print("(SF_STOCKFISH non défini : test d'intégration sauté)")
    return 
  end
  local ffi = require("ffi")
  local jeu = require("bg_echecs")
  local CoupsUci = require("coups_uci")
  local file = { }
  local um = {
    scheduleIn = function(self, delai, fn)
      file[#file + 1] = fn
      return fn
    end,
    unschedule = function(self, fn)
      do
        local _accum_0 = { }
        local _len_0 = 1
        for _index_0 = 1, #file do
          local f = file[_index_0]
          if f ~= fn then
            _accum_0[_len_0] = f
            _len_0 = _len_0 + 1
          end
        end
        file = _accum_0
      end
    end,
    setDirty = function()
      return true
    end,
    close = function()
      return true
    end
  }
  local adv = AdversaireUci.nouveau({
    niveau = 3,
    chemin = chemin,
    uimanager = um
  })
  local ok, err = adv:demarrer()
  helpers.assertTrue(ok, "démarrage Stockfish : " .. tostring(err))
  jeu:commencer()
  local coups = { }
  local _list_0 = {
    "e2e4",
    "g1f3",
    "f1c4",
    "b1c3",
    "d2d3"
  }
  for _index_0 = 1, #_list_0 do
    local coup_h = _list_0[_index_0]
    local okh, errh = CoupsUci.appliquer(jeu, coup_h)
    helpers.assertTrue(okh, "coup humain " .. tostring(coup_h) .. " refusé : " .. tostring(errh))
    coups[#coups + 1] = coup_h
    local rep = nil
    adv:reflechir({
      coups_uci = coups,
      fen = nil
    }, function(c)
      rep = c
    end)
    local garde = 0
    while rep == nil and garde < 5000 do
      local taches = file
      file = { }
      for _index_1 = 1, #taches do
        local f = taches[_index_1]
        f()
      end
      if rep == nil then
        pcall(function()
          return ffi.C.usleep(10000)
        end)
      end
      garde = garde + 1
    end
    helpers.assertTrue(rep, "réponse de la machine attendue")
    local okm, errm = CoupsUci.appliquer(jeu, rep)
    helpers.assertTrue(okm, "coup machine " .. tostring(rep) .. " refusé : " .. tostring(errm))
    coups[#coups + 1] = rep
  end
  helpers.assertEqual(#coups, 10, "10 demi-coups joués")
  adv:fermer()
  return helpers.assertFalse(adv:disponible())
end))
push(helpers.runTest("delai_min : coup rapide rendu après 300 ms, pas avant", function()
  local t = 0
  local m, um, adv
  do
    local _obj_0 = nouveau({
      horloge = (function()
        return t
      end),
      delai_min = 300
    })
    m, um, adv = _obj_0[1], _obj_0[2], _obj_0[3]
  end
  adv:demarrer()
  local appels = 0
  adv:reflechir({
    coups_uci = { }
  }, function(c)
    appels = appels + 1
  end)
  um:avancer_temps(0.05)
  helpers.assertEqual(appels, 0, "aucun rappel avant le délai")
  helpers.assertEqual(um:pending(), 1, "le rappel différé est planifié")
  um:avancer_temps(0.29)
  helpers.assertEqual(appels, 0, "toujours rien avant 300 ms")
  um:avancer_temps(0.02)
  helpers.assertEqual(appels, 1, "rappel après 300 ms")
  return helpers.assertEqual(um:pending(), 0, "plus aucune tâche")
end))
push(helpers.runTest("delai_min : coup lent (> delai_min) rendu sans délai", function()
  local t = 0
  local m, um, adv
  do
    local _obj_0 = nouveau({
      horloge = (function()
        return t
      end),
      delai_min = 300
    })
    m, um, adv = _obj_0[1], _obj_0[2], _obj_0[3]
  end
  adv:demarrer()
  local appels = 0
  adv:reflechir({
    coups_uci = { }
  }, function(c)
    appels = appels + 1
  end)
  t = 500
  um:avancer_temps(0.05)
  helpers.assertEqual(appels, 1, "rappel immédiat (durée >= delai_min)")
  return helpers.assertEqual(um:pending(), 0, "aucune tâche différée")
end))
push(helpers.runTest("delai_min : annuler pendant le délai -> aucun rappel", function()
  local t = 0
  local m, um, adv
  do
    local _obj_0 = nouveau({
      horloge = (function()
        return t
      end),
      delai_min = 300
    })
    m, um, adv = _obj_0[1], _obj_0[2], _obj_0[3]
  end
  adv:demarrer()
  local appels = 0
  adv:reflechir({
    coups_uci = { }
  }, function(c)
    appels = appels + 1
  end)
  um:avancer_temps(0.05)
  helpers.assertEqual(um:pending(), 1, "rappel différé en attente")
  adv:annuler()
  helpers.assertEqual(um:pending(), 0, "tâche différée déplanifiée")
  um:avancer_temps(1)
  return helpers.assertEqual(appels, 0, "aucun rappel après annulation")
end))
push(helpers.runTest("delai_min : fermer pendant le délai -> aucun rappel", function()
  local t = 0
  local m, um, adv
  do
    local _obj_0 = nouveau({
      horloge = (function()
        return t
      end),
      delai_min = 300
    })
    m, um, adv = _obj_0[1], _obj_0[2], _obj_0[3]
  end
  adv:demarrer()
  local appels = 0
  adv:reflechir({
    coups_uci = { }
  }, function(c)
    appels = appels + 1
  end)
  um:avancer_temps(0.05)
  adv:fermer()
  helpers.assertEqual(um:pending(), 0, "tâche différée déplanifiée par fermer")
  um:avancer_temps(1)
  return helpers.assertEqual(appels, 0, "aucun rappel après fermeture")
end))
push(helpers.runTest("delai_min 0 : comportement actuel (rappel immédiat)", function()
  local m, um, adv
  do
    local _obj_0 = nouveau({
      delai_min = 0
    })
    m, um, adv = _obj_0[1], _obj_0[2], _obj_0[3]
  end
  adv:demarrer()
  local appels = 0
  adv:reflechir({
    coups_uci = { }
  }, function(c)
    appels = appels + 1
  end)
  um:avancer_temps(0.05)
  helpers.assertEqual(appels, 1, "rappel immédiat sans délai")
  return helpers.assertEqual(um:pending(), 0, "aucune tâche différée")
end))
push(helpers.runTest("mort du moteur : relance unique, meme position rejouee", function()
  local m1 = FauxMoteur.nouveau({
    ignorer_go = true
  })
  m1.mort = function()
    return true
  end
  local m2 = FauxMoteur.nouveau()
  local um = FauxUIManager.nouveau()
  local fabriques = 0
  local ancien_transport = Uci.transport_processus
  local ok, err = pcall(function()
    Uci.transport_processus = function(chemin)
      fabriques = fabriques + 1
      return fabriques == 1 and m1 or m2
    end
    local adv = AdversaireUci.nouveau({
      niveau = 5,
      chemin = "/faux/stockfish",
      uimanager = um,
      delai_min = 0,
      max_sondages = 20
    })
    helpers.assertTrue(adv:demarrer())
    local coups = { }
    adv:reflechir({
      coups_uci = {
        "e2e4"
      }
    }, function(c)
      coups[#coups + 1] = c
    end)
    um:avancer()
    helpers.assertEqual(fabriques, 2, "exactement UN nouveau processus")
    helpers.assertTrue(m1.ferme, "l'ancien transport est referme")
    helpers.assertFalse(m2.ferme, "le nouveau moteur est vivant")
    helpers.assertEqual(coups[1], "e2e4", "le coup rendu vient du moteur relance")
    local trouve = false
    local _list_0 = m2.envoyees
    for _index_0 = 1, #_list_0 do
      local l = _list_0[_index_0]
      if l == "position startpos moves e2e4" then
        trouve = true
      end
    end
    helpers.assertTrue(trouve, "la position de la recherche doit etre rejouee")
    return adv:fermer()
  end)
  Uci.transport_processus = ancien_transport
  if not (ok) then
    return error(err)
  end
end))
if not helpers.report(results) then
  os.exit(1)
end
return print("All tests passed")
