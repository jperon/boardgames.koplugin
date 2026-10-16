local helpers = require("test.helpers")
local Adversaire = require("adversaire")
local Recherche = require("bg_search")
local FauxUIManager = require("test.faux_uimanager")
local Morpion = require("test.jeu_morpion")
local CheckersEngine = require("bg_checkers")
local AiCheckers = require("ai_checkers")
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
local clone_eng
clone_eng = function(eng)
  local c = CheckersEngine({
    board_size = eng.board_size,
    king_flying = eng.king_flying,
    pawn_captures_backward = eng.pawn_captures_backward
  })
  c:deserialize(eng:serialize())
  if eng.active_piece then
    c.active_piece = c.selected
    c:calculate_valid_moves()
  end
  return c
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
push(helpers.runTest("adversaire : délai planifié en SECONDES (<= 0.1)", function()
  local uim = FauxUIManager.new()
  local adv = Adversaire.nouveau({
    niveau = 1,
    uim = uim
  })
  adv:reflechir(Morpion.nouveau("........."), function(c) end)
  helpers.assertEqual(#uim.planifies, 1, "une tranche planifiée")
  local delai = uim.planifies[1].delai
  return helpers.assertTrue(delai <= 0.1, "délai en secondes attendu (<= 0.1), obtenu " .. tostring(delai))
end))
push(helpers.runTest("adversaire : budget borné en TEMPS RÉEL (budget + une tranche)", function()
  local t = 0
  local horloge
  horloge = function()
    t = t + 10
    return t
  end
  local uim = FauxUIManager.new()
  local adv = Adversaire.nouveau({
    niveau = 8,
    uim = uim,
    horloge = horloge,
    tranche = 100
  })
  local eng = CheckersEngine({
    board_size = 10
  })
  local ai = AiCheckers.depuis_jeu(eng)
  local fait = nil
  adv:reflechir(ai, function(c)
    fait = c
  end)
  local budget = adv.recherche.temps
  uim:drain()
  helpers.assertTrue(fait ~= nil, "un coup a été rendu")
  local ecoule = t - adv.debut
  return helpers.assertTrue(ecoule <= budget + adv.tranche, "durée simulée " .. tostring(ecoule) .. " > budget+tranche " .. tostring(budget + adv.tranche))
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
push(helpers.runTest("checkers : coup machine rejoué par clics == coup du moteur", function()
  math.randomseed(99)
  for partie = 1, 20 do
    local eng = CheckersEngine({
      board_size = 10,
      king_flying = true,
      pawn_captures_backward = true
    })
    local ai = AiCheckers.depuis_jeu(eng)
    local coup = Recherche.meilleur_coup(ai, {
      niveau = 3
    })
    helpers.assertTrue(coup ~= nil, "partie " .. tostring(partie) .. " : aucun coup rendu")
    local clics = ai:vers_clics(coup)
    ai:jouer(coup)
    local replay = clone_eng(eng)
    local dx, dy
    do
      local _obj_0 = clics[1]
      dx, dy = _obj_0[1], _obj_0[2]
    end
    helpers.assertTrue(replay:select_piece(dx, dy), "partie " .. tostring(partie) .. " : sélection départ " .. tostring(dx) .. "," .. tostring(dy))
    for i = 2, #clics do
      local mx, my
      do
        local _obj_0 = clics[i]
        mx, my = _obj_0[1], _obj_0[2]
      end
      helpers.assertTrue(replay:move(mx, my), "partie " .. tostring(partie) .. " : clic " .. tostring(i) .. " en " .. tostring(mx) .. "," .. tostring(my) .. " refusé")
    end
    for y = 1, 10 do
      for x = 1, 10 do
        local p = replay.board[y][x]
        local code = (p and p:type()) or 0
        helpers.assertEqual(ai.c[(y - 1) * 10 + x], code, "partie " .. tostring(partie) .. " : case " .. tostring(x) .. "," .. tostring(y))
      end
    end
  end
  return true
end))
push(helpers.runTest("adversaire : delai_min retarde un coup rapide (>= 300 ms)", function()
  local t = 0
  local uim = FauxUIManager.new()
  local adv = Adversaire.nouveau({
    niveau = 1,
    uim = uim,
    horloge = (function()
      return t
    end),
    delai_min = 300
  })
  local appels = 0
  adv:reflechir(Morpion.nouveau("........."), function(c)
    appels = appels + 1
  end)
  uim:avancer_temps(0)
  helpers.assertEqual(appels, 0, "aucun rappel avant le délai")
  helpers.assertEqual(uim:pending(), 1, "le rappel différé est planifié")
  uim:avancer_temps(0.299)
  helpers.assertEqual(appels, 0, "toujours rien avant 300 ms")
  uim:avancer_temps(0.05)
  helpers.assertEqual(appels, 1, "rappel après 300 ms")
  return helpers.assertEqual(uim:pending(), 0, "plus aucune tâche")
end))
push(helpers.runTest("adversaire : coup lent (> delai_min) rendu sans délai", function()
  local t = 0
  local uim = FauxUIManager.new()
  local adv = Adversaire.nouveau({
    niveau = 1,
    uim = uim,
    horloge = (function()
      return t
    end),
    delai_min = 300
  })
  local appels = 0
  adv:reflechir(Morpion.nouveau("........."), function(c)
    appels = appels + 1
  end)
  t = 500
  uim:avancer_temps(0)
  helpers.assertEqual(appels, 1, "rappel immédiat (durée >= delai_min)")
  return helpers.assertEqual(uim:pending(), 0, "aucune tâche différée")
end))
push(helpers.runTest("adversaire : annuler pendant le délai -> aucun rappel", function()
  local t = 0
  local uim = FauxUIManager.new()
  local adv = Adversaire.nouveau({
    niveau = 1,
    uim = uim,
    horloge = (function()
      return t
    end),
    delai_min = 300
  })
  local appels = 0
  adv:reflechir(Morpion.nouveau("........."), function(c)
    appels = appels + 1
  end)
  uim:avancer_temps(0)
  helpers.assertEqual(uim:pending(), 1, "rappel différé en attente")
  adv:annuler()
  helpers.assertEqual(uim:pending(), 0, "tâche différée déplanifiée")
  uim:avancer_temps(1)
  return helpers.assertEqual(appels, 0, "aucun rappel après annulation")
end))
push(helpers.runTest("adversaire : fermer pendant le délai -> aucun rappel", function()
  local t = 0
  local uim = FauxUIManager.new()
  local adv = Adversaire.nouveau({
    niveau = 1,
    uim = uim,
    horloge = (function()
      return t
    end),
    delai_min = 300
  })
  local appels = 0
  adv:reflechir(Morpion.nouveau("........."), function(c)
    appels = appels + 1
  end)
  uim:avancer_temps(0)
  adv:fermer()
  helpers.assertEqual(uim:pending(), 0, "tâche différée déplanifiée par fermer")
  uim:avancer_temps(1)
  return helpers.assertEqual(appels, 0, "aucun rappel après fermeture")
end))
push(helpers.runTest("adversaire : delai_min 0 -> rappel immédiat (comportement actuel)", function()
  local uim = FauxUIManager.new()
  local adv = Adversaire.nouveau({
    niveau = 1,
    uim = uim,
    delai_min = 0
  })
  local appels = 0
  adv:reflechir(Morpion.nouveau("........."), function(c)
    appels = appels + 1
  end)
  uim:avancer_temps(0)
  helpers.assertEqual(appels, 1, "rappel immédiat sans délai")
  return helpers.assertEqual(uim:pending(), 0, "aucune tâche différée")
end))
push(helpers.runTest("adversaire : moteur injecté appelé avec (position, niveau, horloge)", function()
  local uim = FauxUIManager.new()
  local recu = { }
  local t = 0
  local moteur
  moteur = function(position, niveau, horloge)
    recu.position = position
    recu.niveau = niveau
    recu.horloge = horloge
    local obj = {
      temps = 42,
      stop = false
    }
    obj.avancer = function(soi, ms)
      return true, 77
    end
    return obj
  end
  local adv = Adversaire.nouveau({
    niveau = 6,
    uim = uim,
    horloge = (function()
      return t
    end),
    moteur = moteur
  })
  local position = Morpion.nouveau(".........")
  local coup = nil
  local appels = 0
  adv:reflechir(position, function(c)
    appels = appels + 1
    coup = c
  end)
  helpers.assertTrue(recu.position == position, "la position est transmise telle quelle")
  helpers.assertEqual(recu.niveau, 6, "le niveau est transmis")
  helpers.assertTrue(recu.horloge ~= nil, "l'horloge est transmise")
  uim:drain()
  helpers.assertEqual(appels, 1, "rappel appelé une fois")
  return helpers.assertEqual(coup, 77, "le coup du moteur injecté est rendu tel quel")
end))
push(helpers.runTest("adversaire : moteur injecté annulé -> aucun rappel", function()
  local uim = FauxUIManager.new()
  local moteur
  moteur = function()
    local obj = {
      temps = 10000,
      stop = false
    }
    obj.avancer = function(soi, ms)
      return false, 0
    end
    return obj
  end
  local adv = Adversaire.nouveau({
    niveau = 4,
    uim = uim,
    moteur = moteur
  })
  local appels = 0
  adv:reflechir(Morpion.nouveau("........."), function(c)
    appels = appels + 1
  end)
  helpers.assertEqual(uim:pending(), 1, "une tranche planifiée")
  adv:annuler()
  helpers.assertEqual(uim:pending(), 0, "tâche déplanifiée")
  uim:drain()
  return helpers.assertEqual(appels, 0, "aucun rappel après annulation")
end))
push(helpers.runTest("adversaire : SANS moteur injecté, bg_search reste le moteur (non-régression)", function()
  local uim = FauxUIManager.new()
  local adv = Adversaire.nouveau({
    niveau = 1,
    uim = uim
  })
  local position = Morpion.nouveau(".........")
  adv:reflechir(position, function() end)
  helpers.assertTrue(adv.recherche ~= nil, "une recherche est créée")
  helpers.assertEqual(adv.recherche.class, nil, "bg_search : pas de table de metatables")
  helpers.assertTrue(adv.recherche.temps > 0, "budget de temps issu du niveau")
  uim:drain()
  helpers.assertTrue(adv.recherche == nil, "la recherche est libérée après le rappel")
  local position2 = Morpion.nouveau(".........")
  local adv2 = Adversaire.nouveau({
    niveau = 6,
    uim = uim
  })
  local fait = nil
  adv2:reflechir(position2, function(c)
    fait = c
  end)
  uim:drain()
  local attendu = Recherche.meilleur_coup(Morpion.nouveau("........."), {
    niveau = 6
  })
  return helpers.assertEqual(fait, attendu, "le coup par défaut reste celui de bg_search")
end))
if not helpers.report(results) then
  os.exit(1)
end
return print("All tests passed")
