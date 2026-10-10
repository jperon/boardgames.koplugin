local helpers = require("test.helpers")
local Latrunculorum = require("ai_latrunculorum")
local Recherche = require("bg_search")
local concat
concat = table.concat
local results = { }
local push
push = function(v)
  results[#results + 1] = v
end
local idx
idx = function(x, y)
  return (y - 1) * 8 + x
end
local construire
construire = function(specs, trait, opts)
  local j = Latrunculorum.nouveau(opts)
  j.phase = 2
  j.pp = {
    20,
    20
  }
  for _index_0 = 1, #specs do
    local s = specs[_index_0]
    j.b[idx(s[1], s[2])] = s[3]
  end
  j.trait = trait
  j:recalculer_hachage()
  return j
end
local trouver
trouver = function(coups, depart, derniere)
  for _index_0 = 1, #coups do
    local c = coups[_index_0]
    if c.type == "tour" and c.depart[1] == depart[1] and c.depart[2] == depart[2] then
      local last = c.chemin[#c.chemin]
      if last[1] == derniere[1] and last[2] == derniere[2] then
        return c
      end
    end
  end
  return nil
end
local cle_coup
cle_coup = function(c)
  if c.type == "placement" then
    return "p" .. tostring(c.x) .. "," .. tostring(c.y)
  else
    local parts = {
      tostring(c.depart[1]) .. "," .. tostring(c.depart[2])
    }
    local _list_0 = c.chemin
    for _index_0 = 1, #_list_0 do
      local s = _list_0[_index_0]
      parts[#parts + 1] = tostring(s[1]) .. "," .. tostring(s[2])
    end
    local pr = { }
    local _list_1 = c.prises
    for _index_0 = 1, #_list_1 do
      local p = _list_1[_index_0]
      pr[#pr + 1] = tostring(p[1]) .. "," .. tostring(p[2])
    end
    return tostring(concat(parts, ">")) .. "|" .. tostring(concat(pr, ","))
  end
end
local liste_cles
liste_cles = function(coups)
  return concat((function()
    local _accum_0 = { }
    local _len_0 = 1
    for _index_0 = 1, #coups do
      local c = coups[_index_0]
      _accum_0[_len_0] = cle_coup(c)
      _len_0 = _len_0 + 1
    end
    return _accum_0
  end)(), " ; ")
end
push(helpers.runTest("latrunculorum : pièce marquée immobile et non sautable pendant l'enchaînement (Figurinae Captae Immobiles)", function()
  local j = construire({
    {
      1,
      1,
      1
    },
    {
      7,
      7,
      1
    },
    {
      2,
      1,
      2
    },
    {
      4,
      1,
      2
    },
    {
      8,
      8,
      2
    }
  }, 1)
  local coups = j:coups()
  helpers.assertEqual(#coups, 2, "2 enchaînements attendus, " .. tostring(#coups) .. " générés : " .. tostring(liste_cles(coups)))
  for _index_0 = 1, #coups do
    local c = coups[_index_0]
    local _list_0 = c.chemin
    for _index_1 = 1, #_list_0 do
      local s = _list_0[_index_1]
      helpers.assertFalse(s[1] == 1 and s[2] == 1, "retour sur la case de départ interdit : " .. tostring(cle_coup(c)))
    end
  end
  local c = trouver(coups, {
    1,
    1
  }, {
    3,
    1
  })
  helpers.assertTrue(c ~= nil, "le premier saut doit être généré : " .. tostring(liste_cles(coups)))
  helpers.assertEqual(#c.prises, 1, "le saut (1,1)-(3,1) capture (2,1)")
  j:jouer(c)
  helpers.assertEqual(j.b[idx(2, 1)], 4, "la pièce noire (2,1) doit être marquée (4)")
  local _list_0 = j:coups()
  for _index_0 = 1, #_list_0 do
    local t = _list_0[_index_0]
    helpers.assertFalse(t.depart[1] == 2 and t.depart[2] == 1, "la pièce marquée (2,1) ne peut pas partir")
  end
  return helpers.assertEqual(#j:coups(), 1, "le coup du joueur 2 doit être unique : " .. tostring(liste_cles(j:coups())))
end))
push(helpers.runTest("latrunculorum : retrait au tour suivant (Remotio Figurinarum Captarum)", function()
  local j = construire({
    {
      1,
      1,
      1
    },
    {
      7,
      7,
      1
    },
    {
      2,
      1,
      2
    },
    {
      2,
      2,
      2
    },
    {
      8,
      8,
      2
    }
  }, 1)
  local c = trouver(j:coups(), {
    1,
    1
  }, {
    3,
    1
  })
  helpers.assertTrue(c ~= nil, "le saut (1,1)->(3,1) doit être généré : " .. tostring(liste_cles(j:coups())))
  j:jouer(c)
  helpers.assertEqual(j.trait, 2, "trait du joueur 2 après le saut")
  helpers.assertEqual(j.b[idx(2, 1)], 4, "pièce noire marquée (4) mais encore sur le plateau")
  local a_retirer = j:pieces_a_retirer()
  helpers.assertEqual(#a_retirer, 1, "une pièce à retirer pour le trait")
  helpers.assertEqual(a_retirer[1][1], 2, "x de la pièce à retirer")
  helpers.assertEqual(a_retirer[1][2], 1, "y de la pièce à retirer")
  local tours = j:coups()
  local trouve = false
  local pour_depart = false
  for _index_0 = 1, #tours do
    local t = tours[_index_0]
    if t.depart[1] == 2 and t.depart[2] == 1 then
      pour_depart = true
    end
    if t.depart[1] == 2 and t.depart[2] == 2 and t.chemin[1][1] == 2 and t.chemin[1][2] == 1 then
      trouve = true
    end
  end
  helpers.assertTrue(trouve, "case marquée traitée comme vide : (2,2)->(2,1) attendu : " .. tostring(liste_cles(tours)))
  helpers.assertFalse(pour_depart, "aucune pièce marquée comme départ : " .. tostring(liste_cles(tours)))
  local depart = nil
  for _index_0 = 1, #tours do
    local t = tours[_index_0]
    if t.depart[1] == 8 and t.depart[2] == 8 then
      depart = t
    end
  end
  helpers.assertTrue(depart ~= nil, "coup (8,8) attendu : " .. tostring(liste_cles(tours)))
  j:jouer(depart)
  helpers.assertEqual(j.b[idx(2, 1)], 0, "marque retirée par le coup du joueur 2")
  helpers.assertEqual(#j:pieces_a_retirer(), 0, "plus rien à retirer")
  j:annuler()
  helpers.assertEqual(j.b[idx(2, 1)], 4, "marque restaurée par annuler")
  return helpers.assertEqual(j.trait, 2, "trait restauré par annuler")
end))
push(helpers.runTest("latrunculorum : libération quand un encercleur est capturé (Liberatio e Cinctura per Capturam Alterius)", function()
  local j = construire({
    {
      3,
      3,
      2
    },
    {
      8,
      8,
      2
    },
    {
      4,
      4,
      4
    },
    {
      3,
      4,
      1
    },
    {
      5,
      4,
      1
    },
    {
      7,
      7,
      1
    }
  }, 2)
  local c = trouver(j:coups(), {
    3,
    3
  }, {
    3,
    5
  })
  helpers.assertTrue(c ~= nil, "le saut (3,3)->(3,5) doit être généré : " .. tostring(liste_cles(j:coups())))
  j:jouer(c)
  helpers.assertEqual(j.b[idx(3, 4)], 3, "l'encercleur blanc (3,4) est marqué (3)")
  helpers.assertEqual(j.b[idx(4, 4)], 2, "le noir (4,4) est libéré (à nouveau actif)")
  helpers.assertEqual(j.trait, 1, "trait du joueur 1")
  j:annuler()
  helpers.assertEqual(j.b[idx(3, 4)], 1, "encercleur restauré actif")
  helpers.assertEqual(j.b[idx(4, 4)], 4, "marque (4,4) restaurée")
  return helpers.assertEqual(j.trait, 2, "trait restauré")
end))
push(helpers.runTest("latrunculorum : placement initial (Phases Ludi)", function()
  local j = Latrunculorum.nouveau()
  helpers.assertEqual(j.phase, 1, "phase 1 au départ")
  helpers.assertEqual(j.trait, 1, "les Blancs commencent")
  helpers.assertEqual(#j:coups(), 64, "64 cases vides à la première pose")
  j:jouer({
    type = "placement",
    x = 1,
    y = 1
  })
  helpers.assertEqual(j.trait, 2, "au tour des Noirs")
  helpers.assertEqual(j.b[idx(1, 1)], 1, "pièce blanche posée en (1,1)")
  for n = 2, 40 do
    j:jouer(j:coups()[1])
  end
  helpers.assertEqual(j.phase, 2, "phase 2 après 40 poses")
  helpers.assertEqual(j.trait, 1, "les Blancs entament la phase 2")
  helpers.assertEqual(j.pp[1], 20, "20 pièces blanches posées")
  return helpers.assertEqual(j.pp[2], 20, "20 pièces noires posées")
end))
push(helpers.runTest("latrunculorum : capture forcée (Regulae Motionum)", function()
  local j = construire({
    {
      1,
      1,
      1
    },
    {
      7,
      7,
      1
    },
    {
      2,
      1,
      2
    },
    {
      8,
      8,
      2
    }
  }, 1)
  local coups = j:coups()
  helpers.assertEqual(#coups, 1, "seul le saut capturant est jouable : " .. tostring(liste_cles(coups)))
  local c = coups[1]
  helpers.assertEqual(c.chemin[1][1], 3, "le saut va en (3,1)")
  return helpers.assertEqual(#c.prises, 1, "le saut capture (2,1)")
end))
push(helpers.runTest("latrunculorum : capture en coin (Regulae Capturae)", function()
  local j = construire({
    {
      1,
      1,
      1
    },
    {
      2,
      1,
      2
    },
    {
      1,
      3,
      2
    },
    {
      8,
      8,
      2
    },
    {
      7,
      7,
      1
    }
  }, 2)
  local c = trouver(j:coups(), {
    1,
    3
  }, {
    1,
    2
  })
  helpers.assertTrue(c ~= nil, "le simple (1,3)->(1,2) doit être généré : " .. tostring(liste_cles(j:coups())))
  j:jouer(c)
  return helpers.assertEqual(j.b[idx(1, 1)], 3, "le coin (1,1) blanc est marqué (3)")
end))
push(helpers.runTest("latrunculorum : mouvement entre deux ennemis sans capture (Regulae Capturae)", function()
  local j = construire({
    {
      2,
      4,
      1
    },
    {
      4,
      4,
      1
    },
    {
      3,
      3,
      2
    },
    {
      8,
      8,
      2
    },
    {
      7,
      7,
      2
    }
  }, 2)
  local c = trouver(j:coups(), {
    3,
    3
  }, {
    3,
    4
  })
  helpers.assertTrue(c ~= nil, "le simple (3,3)->(3,4) doit être généré : " .. tostring(liste_cles(j:coups())))
  j:jouer(c)
  helpers.assertEqual(j.b[idx(3, 4)], 2, "la pièce déplacée reste active (non capturée)")
  return helpers.assertEqual(#j:pieces_a_retirer(), 0, "aucune capture par ce déplacement")
end))
push(helpers.runTest("latrunculorum : fin par une seule pièce (Finis Ludi)", function()
  local j = construire({
    {
      1,
      1,
      1
    },
    {
      1,
      2,
      1
    },
    {
      8,
      8,
      2
    }
  }, 1)
  helpers.assertEqual(j:fin(), Latrunculorum.MAT, "2 pièces contre 1 : les Blancs gagnent")
  return helpers.assertEqual(j:vainqueur(), 1, "vainqueur = Blancs (1)")
end))
push(helpers.runTest("latrunculorum : nul après nul_apres demi-coups (Finis Ludi)", function()
  local j = construire({
    {
      1,
      1,
      1
    },
    {
      8,
      1,
      1
    },
    {
      1,
      8,
      2
    },
    {
      8,
      8,
      2
    }
  }, 1, {
    nul_apres = 4
  })
  local joue
  joue = function(d, a)
    local _list_0 = j:coups()
    for _index_0 = 1, #_list_0 do
      local c = _list_0[_index_0]
      if c.depart[1] == d[1] and c.depart[2] == d[2] and c.chemin[#c.chemin][1] == a[1] and c.chemin[#c.chemin][2] == a[2] then
        j:jouer(c)
        return 
      end
    end
    return error("coup " .. tostring(d[1]) .. "," .. tostring(d[2]) .. "->" .. tostring(a[1]) .. "," .. tostring(a[2]) .. " introuvable")
  end
  joue({
    1,
    1
  }, {
    1,
    2
  })
  joue({
    1,
    8
  }, {
    1,
    7
  })
  joue({
    1,
    2
  }, {
    1,
    3
  })
  joue({
    1,
    7
  }, {
    1,
    6
  })
  helpers.assertEqual(j.demi_sans_capture, 4, "4 demi-coups sans capture")
  helpers.assertEqual(j:fin(), 0, "partie nulle")
  return helpers.assertEqual(j:raison_fin(), "nul", "raison = nul")
end))
push(helpers.runTest("latrunculorum : aller-retour jouer/annuler sur 100 parties aléatoires", function()
  math.randomseed(20261010)
  local etat
  etat = function(j)
    return tostring(concat(j.b, ",")) .. "|" .. tostring(j.trait) .. "|" .. tostring(j.phase) .. "|" .. tostring(j.h1) .. "|" .. tostring(j.h2)
  end
  for partie = 1, 100 do
    local j = Latrunculorum.nouveau()
    local total = 0
    while j:fin() == nil and total < 400 do
      local coups = j:coups()
      if #coups == 0 then
        break
      end
      local c = coups[math.random(#coups)]
      local avant = etat(j)
      j:jouer(c)
      local h1, h2 = j:hachage()
      helpers.assertTrue(h1 == j.h1 and h2 == j.h2, "hachage cohérent après jouer (partie " .. tostring(partie) .. ")")
      j:annuler()
      helpers.assertEqual(etat(j), avant, "état restauré par annuler (partie " .. tostring(partie) .. ", coup " .. tostring(total) .. ")")
      j:jouer(c)
      total = total + 1
    end
  end
  return true
end))
local POSITION_FORCE = {
  {
    2,
    2,
    1
  },
  {
    2,
    4,
    1
  },
  {
    2,
    6,
    1
  },
  {
    2,
    8,
    1
  },
  {
    7,
    2,
    2
  },
  {
    7,
    4,
    2
  },
  {
    7,
    6,
    2
  },
  {
    7,
    8,
    2
  },
  {
    1,
    3,
    1
  },
  {
    1,
    6,
    1
  },
  {
    8,
    3,
    2
  },
  {
    8,
    6,
    2
  },
  {
    4,
    1,
    1
  },
  {
    5,
    1,
    1
  },
  {
    4,
    8,
    2
  },
  {
    5,
    8,
    2
  }
}
local position_force
position_force = function()
  local j = Latrunculorum.nouveau()
  j.phase = 2
  j.pp = {
    20,
    20
  }
  for _index_0 = 1, #POSITION_FORCE do
    local s = POSITION_FORCE[_index_0]
    j.b[idx(s[1], s[2])] = s[3]
  end
  j.trait = 1
  j:recalculer_hachage()
  return j
end
local jouer_partie
jouer_partie = function(niveau_blanc, niveau_noir)
  local j = position_force()
  local n = 0
  while true do
    local f = j:fin()
    if f ~= nil then
      local w = (f > 0 and j.trait) or (f < 0 and 3 - j.trait) or 0
      return w, n
    end
    local coups = j:coups()
    if #coups == 0 then
      return 0, n
    end
    local lvl = j.trait == 1 and niveau_blanc or niveau_noir
    local c = nil
    if lvl == 0 then
      c = coups[math.random(#coups)]
    else
      c = Recherche.meilleur_coup(j, {
        niveau = lvl
      })
    end
    if not c then
      return nil, n
    end
    j:jouer(c)
    n = n + 1
    if n > 300 then
      return "nul", n
    end
  end
end
push(helpers.runTest("latrunculorum : force, niveau 5 bat niveau 1 (>= 4/6)", function()
  math.randomseed(20261010)
  local victoires = 0
  for g = 1, 6 do
    local lb = (g % 2 == 1) and 5 or 1
    local ln = (g % 2 == 1) and 1 or 5
    local w = jouer_partie(lb, ln)
    if (w == 1 and lb == 5) or (w == 2 and ln == 5) then
      victoires = victoires + 1
    end
  end
  return helpers.assertTrue(victoires >= 4, "niveau 5 doit gagner >= 4/6, obtenu " .. tostring(victoires))
end))
push(helpers.runTest("latrunculorum : force, niveau 3 bat un joueur aléatoire (>= 5/6)", function()
  math.randomseed(20261010)
  local victoires = 0
  for g = 1, 6 do
    local lb = (g % 2 == 1) and 3 or 0
    local ln = (g % 2 == 1) and 0 or 3
    local w = jouer_partie(lb, ln)
    if (w == 1 and lb == 3) or (w == 2 and ln == 3) then
      victoires = victoires + 1
    end
  end
  return helpers.assertTrue(victoires >= 5, "niveau 3 doit gagner >= 5/6, obtenu " .. tostring(victoires))
end))
push(helpers.runTest("latrunculorum : exporter!/importer, aller-retour sur 50 parties aleatoires", function()
  math.randomseed(20261011)
  for partie = 1, 50 do
    local j = Latrunculorum.nouveau()
    local cible = math.random(1, 20)
    local n = 0
    while n < cible and j:fin() == nil do
      local coups = j:coups()
      if #coups == 0 then
        break
      end
      j:jouer(coups[math.random(#coups)])
      n = n + 1
    end
    local texte = j:exporter()
    local j2 = Latrunculorum.importer(texte)
    helpers.assertEqual(liste_cles(j2:coups()), liste_cles(j:coups()), "memes coups legaux (partie " .. tostring(partie) .. ")")
    helpers.assertEqual(j2:fin(), j:fin(), "meme fin! (partie " .. tostring(partie) .. ")")
    helpers.assertEqual(j2:vainqueur(), j:vainqueur(), "meme vainqueur (partie " .. tostring(partie) .. ")")
    helpers.assertEqual(j2:raison_fin(), j:raison_fin(), "meme raison de fin (partie " .. tostring(partie) .. ")")
    local h1, h2 = j2:hachage()
    helpers.assertEqual(tostring(h1) .. "," .. tostring(h2), tostring(j.h1) .. "," .. tostring(j.h2), "meme hachage (partie " .. tostring(partie) .. ")")
    if #j.pile > 0 then
      j:annuler()
      j2:annuler()
      helpers.assertEqual(tostring(j.h1) .. "," .. tostring(j.h2), tostring(j2.h1) .. "," .. tostring(j2.h2), "annuler (partie " .. tostring(partie) .. ")")
      helpers.assertEqual(liste_cles(j2:coups()), liste_cles(j:coups()), "coups apres annuler (partie " .. tostring(partie) .. ")")
    end
  end
end))
if not helpers.report(results) then
  os.exit(1)
end
return print("All tests passed")
