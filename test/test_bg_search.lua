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
local sort
sort = table.sort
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
push(helpers.runTest("scores_racine : un score par coup légal, position intacte", function()
  local j = Morpion.nouveau("X...O....")
  local avant = { }
  for i = 1, 9 do
    avant[i] = j.c[i]
  end
  local scores = Recherche.scores_racine(j, {
    profondeur = 3
  })
  helpers.assertEqual(#scores, #j:coups(), "un score par coup légal")
  local vus = { }
  for _index_0 = 1, #scores do
    local s = scores[_index_0]
    helpers.assertFalse(vus[s.coup], "coup dupliqué")
    vus[s.coup] = true
    helpers.assertTrue(type(s.score) == "number", "score numérique")
  end
  for i = 1, 9 do
    helpers.assertEqual(j.c[i], avant[i], "case " .. tostring(i) .. " inchangée")
  end
end))
push(helpers.runTest("scores_racine : le meilleur vaut meilleur_coup à profondeur égale", function()
  local positions = {
    "X...O....",
    "XX.OO....",
    "XOX.OO.X.",
    "..OXX.XO.",
    "OO.X..X.."
  }
  for _index_0 = 1, #positions do
    local cases = positions[_index_0]
    local j1 = Morpion.nouveau(cases)
    local j2 = Morpion.nouveau(cases)
    local scores = Recherche.scores_racine(j1, {
      profondeur = 4
    })
    local meilleur, meilleur_score = nil, nil
    for _index_1 = 1, #scores do
      local s = scores[_index_1]
      if meilleur == nil or s.score > meilleur_score then
        meilleur, meilleur_score = s.coup, s.score
      end
    end
    local attendu = Recherche.meilleur_coup(j2, {
      profondeur = 4,
      temps = 5000
    })
    helpers.assertEqual(meilleur, attendu, "position " .. tostring(cases))
  end
end))
push(helpers.runTest("scores_racine : rendu par tranches", function()
  local j = Morpion.nouveau(".........")
  local r = Recherche.scores_nouveau(j, {
    profondeur = 12
  })
  local fini = r:avancer_scores(1)
  helpers.assertFalse(fini, "doit rendre la main après 1 ms")
  fini = false
  local scores = nil
  while not fini do
    fini, scores = r:avancer_scores(50)
  end
  return helpers.assertEqual(#scores, 9, "les 9 cases vides sont scores")
end))
local top2
top2 = function(scores)
  local t = { }
  for i, s in ipairs(scores) do
    t[i] = {
      score = s.score,
      i = i,
      coup = s.coup
    }
  end
  sort(t, function(a, b)
    if a.score ~= b.score then
      return a.score > b.score
    else
      return a.i < b.i
    end
  end)
  return t[1], t[2]
end
push(helpers.runTest("scores_racine elaguer : même meilleur, même deuxième, même indice", function()
  math.randomseed(2026)
  local proto = AiCheckers.depuis_jeu(CheckersEngine({
    board_size = 8
  }))
  local joues = { }
  for _ = 1, 6 do
    local l = proto:coups()
    if #l == 0 then
      break
    end
    local c = l[math.random(#l)]
    joues[#joues + 1] = c
    proto:jouer(c)
  end
  for p = 0, 3 do
    local ref = AiCheckers.depuis_jeu(CheckersEngine({
      board_size = 8
    }))
    for k = 1, p do
      ref:jouer(joues[k])
    end
    local opt = AiCheckers.depuis_jeu(CheckersEngine({
      board_size = 8
    }))
    for k = 1, p do
      opt:jouer(joues[k])
    end
    local a1, a2 = top2(Recherche.scores_racine(ref, {
      profondeur = 4
    }))
    local b1, b2 = top2(Recherche.scores_racine(opt, {
      profondeur = 4,
      elaguer = true
    }))
    helpers.assertTrue(a1 ~= nil and b1 ~= nil, "position " .. tostring(p) .. " : un coup au moins")
    helpers.assertEqual(b1.score, a1.score, "position " .. tostring(p) .. " : meilleur")
    helpers.assertEqual(b1.i, a1.i, "position " .. tostring(p) .. " : indice du meilleur")
    if a2 then
      helpers.assertEqual(b2.score, a2.score, "position " .. tostring(p) .. " : deuxième")
    end
  end
end))
if not helpers.report(results) then
  os.exit(1)
end
return print("All tests passed")
