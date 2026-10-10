local helpers = require("test.helpers")
local AiOthello = require("ai_othello")
local Othello = require("bg_othello")
local Recherche = require("bg_search")
local concat
concat = table.concat
local results = { }
local push
push = function(v)
  results[#results + 1] = v
end
local nouveau_ref
nouveau_ref = function()
  local ref = setmetatable({ }, {
    __index = Othello
  })
  ref:commencer()
  return ref
end
local mouvements_ref
mouvements_ref = function(plateau, joueur)
  local vu = setmetatable({
    plateau = plateau,
    joueur = joueur
  }, {
    __index = Othello
  })
  local m = { }
  for y = 1, 8 do
    for x = 1, 8 do
      if vu:verifier_coup(x, y) then
        m[#m + 1] = (y - 1) * 8 + x
      end
    end
  end
  return m
end
local perft
perft = function(j, d)
  if d == 0 then
    return 1
  end
  local coups = j:coups()
  if #coups == 0 then
    return 1
  end
  local total = 0
  for _index_0 = 1, #coups do
    local c = coups[_index_0]
    j:jouer(c)
    total = total + perft(j, d - 1)
    j:annuler()
  end
  return total
end
local verifier_egalite
verifier_egalite = function(ref, jeu, contexte)
  if ref.joueur ~= jeu.trait then
    error(tostring(contexte) .. " : trait " .. tostring(jeu.trait) .. ", attendu " .. tostring(ref.joueur))
  end
  for y = 1, 8 do
    for x = 1, 8 do
      local v = jeu.c[(y - 1) * 8 + x]
      if ref.plateau[y][x] ~= v then
        error(tostring(contexte) .. " : case (" .. tostring(x) .. "," .. tostring(y) .. ") = " .. tostring(v) .. ", attendu " .. tostring(ref.plateau[y][x]))
      end
    end
  end
  return true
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
local compter
compter = function(c)
  local n1, n2 = 0, 0
  for i = 1, 64 do
    if c[i] == 1 then
      n1 = n1 + 1
    end
    if c[i] == 2 then
      n2 = n2 + 1
    end
  end
  return n1, n2
end
push(helpers.runTest("othello : perft position initiale, profondeurs 1 à 5", function()
  local j = AiOthello.depuis_plateau(nouveau_ref().plateau, 2)
  local attendus = {
    4,
    12,
    56,
    244,
    1396
  }
  for d = 1, 5 do
    helpers.assertEqual(perft(j, d), attendus[d], "perft profondeur " .. tostring(d))
  end
end))
push(helpers.runTest("othello : fin! sur plateau plein = écart de pions", function()
  local plein = { }
  for y = 1, 8 do
    local ligne = { }
    for x = 1, 8 do
      ligne[x] = y <= 4 and 1 or 2
    end
    plein[y] = ligne
  end
  local j = AiOthello.depuis_plateau(plein, 1)
  helpers.assertEqual(#j:coups(), 0, "aucun coup possible sur plateau plein")
  helpers.assertEqual(j:fin(), 0, "32-32 = nul")
  helpers.assertEqual(AiOthello.depuis_plateau(plein, 2):fin(), 0, "32-32 = nul (joueur 2)")
  plein[5][1] = 1
  helpers.assertEqual(AiOthello.depuis_plateau(plein, 1):fin(), AiOthello.MAT, "33-31 = victoire joueur 1")
  return helpers.assertEqual(AiOthello.depuis_plateau(plein, 2):fin(), -AiOthello.MAT, "33-31 = défaite joueur 2")
end))
push(helpers.runTest("othello : différentiel 200 parties aléatoires (coups, plateaux, trait)", function()
  math.randomseed(20261010)
  for partie = 1, 200 do
    local ref = nouveau_ref()
    local jeu = AiOthello.depuis_plateau(ref.plateau, ref.joueur)
    local plies = 0
    while true do
      plies = plies + 1
      if plies > 200 then
        error("partie " .. tostring(partie) .. " : plus de 200 plis")
      end
      local attendus = mouvements_ref(ref.plateau, ref.joueur)
      local coups = jeu:coups()
      local reel
      do
        local _accum_0 = { }
        local _len_0 = 1
        for _index_0 = 1, #coups do
          local c = coups[_index_0]
          if c ~= 0 then
            _accum_0[_len_0] = c
            _len_0 = _len_0 + 1
          end
        end
        reel = _accum_0
      end
      if #reel ~= #attendus then
        error("partie " .. tostring(partie) .. " pli " .. tostring(plies) .. " : " .. tostring(#reel) .. " coups adaptateur, " .. tostring(#attendus) .. " attendus")
      end
      local ref_set = { }
      for _index_0 = 1, #attendus do
        local m = attendus[_index_0]
        ref_set[m] = true
      end
      for _index_0 = 1, #reel do
        local c = reel[_index_0]
        if not ref_set[c] then
          error("partie " .. tostring(partie) .. " pli " .. tostring(plies) .. " : coup " .. tostring(c) .. " inconnu du module othello")
        end
      end
      if #attendus == 0 then
        local adv = mouvements_ref(ref.plateau, 3 - ref.joueur)
        if #adv > 0 then
          if #coups ~= 1 or coups[1] ~= 0 then
            error("partie " .. tostring(partie) .. " pli " .. tostring(plies) .. " : passe attendue, coups = " .. tostring(concat((function()
              local _accum_0 = { }
              local _len_0 = 1
              for _index_0 = 1, #coups do
                local c = coups[_index_0]
                _accum_0[_len_0] = tostring(c)
                _len_0 = _len_0 + 1
              end
              return _accum_0
            end)(), ',')))
          end
        else
          if #coups ~= 0 then
            error("partie " .. tostring(partie) .. " pli " .. tostring(plies) .. " : partie finie attendue (coups = " .. tostring(concat((function()
              local _accum_0 = { }
              local _len_0 = 1
              for _index_0 = 1, #coups do
                local c = coups[_index_0]
                _accum_0[_len_0] = tostring(c)
                _len_0 = _len_0 + 1
              end
              return _accum_0
            end)(), ',')) .. ")")
          end
          verifier_egalite(ref, jeu, "partie " .. tostring(partie) .. " fin de partie")
          local n1, n2 = compter(jeu.c)
          local attendu
          if n1 > n2 then
            attendu = jeu.trait == 1 and AiOthello.MAT or -AiOthello.MAT
          elseif n1 < n2 then
            attendu = jeu.trait == 2 and AiOthello.MAT or -AiOthello.MAT
          else
            attendu = 0
          end
          helpers.assertEqual(jeu:fin(), attendu, "partie " .. tostring(partie) .. " : fin! en fin de partie (" .. tostring(n1) .. "-" .. tostring(n2) .. ")")
          break
        end
      end
      local c = coups[math.random(#coups)]
      if c == 0 then
        ref:passer()
        jeu:jouer(0)
      else
        local x, y = jeu:vers_xy(c)
        ref:placer(x, y)
        jeu:jouer(c)
      end
      verifier_egalite(ref, jeu, "partie " .. tostring(partie) .. " pli " .. tostring(plies))
    end
  end
end))
push(helpers.runTest("othello : annulation jouer/annuler exacte (plateau et hachage)", function()
  math.randomseed(4242)
  local ref = nouveau_ref()
  local jeu = AiOthello.depuis_plateau(ref.plateau, ref.joueur)
  while true do
    local coups = jeu:coups()
    if #coups == 0 then
      break
    end
    local c = coups[math.random(#coups)]
    local c0
    do
      local _accum_0 = { }
      local _len_0 = 1
      local _list_0 = jeu.c
      for _index_0 = 1, #_list_0 do
        local v = _list_0[_index_0]
        _accum_0[_len_0] = v
        _len_0 = _len_0 + 1
      end
      c0 = _accum_0
    end
    local h1, h2, t0 = jeu.h1, jeu.h2, jeu.trait
    local k1, k2 = compter(c0)
    jeu:jouer(c)
    local n1, n2 = compter(jeu.c)
    if jeu.n[1] ~= n1 or jeu.n[2] ~= n2 then
      error("compteurs de pions incohérents après le coup " .. tostring(c) .. " : " .. tostring(jeu.n[1]) .. "-" .. tostring(jeu.n[2]) .. ", attendu " .. tostring(n1) .. "-" .. tostring(n2))
    end
    jeu:annuler()
    if jeu.n[1] ~= k1 or jeu.n[2] ~= k2 then
      error("compteurs de pions non restaurés après annulation du coup " .. tostring(c))
    end
    if jeu.trait ~= t0 then
      error("trait non restauré après annulation du coup " .. tostring(c))
    end
    if jeu.h1 ~= h1 or jeu.h2 ~= h2 then
      error("hachage non restauré après annulation du coup " .. tostring(c))
    end
    for i = 1, 64 do
      if jeu.c[i] ~= c0[i] then
        error("plateau non restauré après annulation du coup " .. tostring(c) .. " (case " .. tostring(i) .. ")")
      end
    end
    jeu:jouer(c)
  end
  return true
end))
push(helpers.runTest("force : niveau 6 bat niveau 1 (au moins 4 victoires sur 6)", function()
  math.randomseed(314159)
  local victoires = 0
  for partie = 1, 6 do
    local ref = nouveau_ref()
    local jeu = AiOthello.depuis_plateau(ref.plateau, ref.joueur)
    local n6 = (partie % 2 == 1) and 2 or 1
    while true do
      local coups = jeu:coups()
      if #coups == 0 then
        break
      end
      local n = (jeu.trait == n6) and 6 or 1
      local coup = Recherche.meilleur_coup(jeu, {
        niveau = n
      })
      helpers.assertTrue(coup ~= nil, "partie " .. tostring(partie) .. " : aucun coup retourné")
      helpers.assertTrue(coup_dans(coups, coup), "partie " .. tostring(partie) .. " : coup " .. tostring(coup) .. " hors de la liste des coups")
      jeu:jouer(coup)
    end
    local n1, n2 = 0, 0
    for i = 1, 64 do
      if jeu.c[i] == 1 then
        n1 = n1 + 1
      end
      if jeu.c[i] == 2 then
        n2 = n2 + 1
      end
    end
    if (n6 == 1 and n1 > n2) or (n6 == 2 and n2 > n1) then
      victoires = victoires + 1
    end
  end
  return helpers.assertTrue(victoires >= 4, "niveau 6 n'a gagné que " .. tostring(victoires) .. " partie(s) sur 6")
end))
if not helpers.report(results) then
  os.exit(1)
end
return print("All tests passed")
