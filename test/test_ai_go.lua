local helpers = require("test.helpers")
local concat
concat = table.concat
local floor
floor = math.floor
local AiGo = require("ai_go")
local BgGo = require("bg_go")
local Score = require("bg_go_score")
local results = { }
local push
push = function(v)
  results[#results + 1] = v
end
local VOIS4 = {
  {
    -1,
    0
  },
  {
    1,
    0
  },
  {
    0,
    -1
  },
  {
    0,
    1
  }
}
local goban
goban = function(n)
  local plateau = { }
  for _ = 1, n do
    local ligne = { }
    for _ = 1, n do
      ligne[#ligne + 1] = 0
    end
    plateau[#plateau + 1] = ligne
  end
  return plateau
end
local tout_noir
tout_noir = function(n)
  local plateau = goban(n)
  for y = 1, n do
    for x = 1, n do
      plateau[y][x] = 1
    end
  end
  return plateau
end
local monter
monter = function(n, liste)
  local plateau = goban(n)
  for _index_0 = 1, #liste do
    local _des_0 = liste[_index_0]
    local x, y, c
    x, y, c = _des_0[1], _des_0[2], _des_0[3]
    plateau[y][x] = c
  end
  return plateau
end
local position
position = function(plateau, opts)
  if opts == nil then
    opts = { }
  end
  return AiGo.nouveau({
    taille = #plateau,
    plateau = plateau,
    joueur = opts.joueur or 1,
    vues = opts.vues,
    komi = opts.komi,
    graine = opts.graine or 20261015,
    adversaire_a_passe = opts.adversaire_a_passe
  })
end
local horloge_fausse
horloge_fausse = function(pas)
  local t = 0
  return function()
    t = t + pas
    return t
  end
end
local jouer_moteur
jouer_moteur = function(pos, niveau, options)
  local m = AiGo.moteur(pos, niveau, options)
  local fini, coup = false, nil
  while true do
    fini, coup = m:avancer(1e9)
    if fini then
      break
    end
  end
  helpers.assertTrue(coup ~= nil, "le moteur doit toujours rendre un coup")
  return coup
end
local contient
contient = function(liste, v)
  for _index_0 = 1, #liste do
    local x = liste[_index_0]
    if x == v then
      return true
    end
  end
  return false
end
local coup_aleatoire
coup_aleatoire = function(jeu, rnd)
  local pos = AiGo.depuis_jeu(jeu)
  local liste = { }
  local _list_0 = pos:coups()
  for _index_0 = 1, #_list_0 do
    local _continue_0 = false
    repeat
      local coup = _list_0[_index_0]
      if coup == 0 then
        _continue_0 = true
        break
      end
      local x, y = pos:vers_xy(coup)
      if not (jeu:verifier_coup(x, y)) then
        _continue_0 = true
        break
      end
      local yeux = true
      for _index_1 = 1, #VOIS4 do
        local v = VOIS4[_index_1]
        local nx, ny = x + v[1], y + v[2]
        local dedans = jeu:dans_plateau(nx, ny)
        if dedans and jeu.plateau[ny][nx] ~= jeu.joueur then
          yeux = false
          break
        end
      end
      if not (yeux) then
        liste[#liste + 1] = {
          x,
          y
        }
      end
      _continue_0 = true
    until true
    if not _continue_0 then
      break
    end
  end
  if #liste == 0 then
    return nil, nil
  end
  local c = liste[rnd() % #liste + 1]
  return c[1], c[2]
end
local aleatoire
aleatoire = function(graine)
  local s = graine % 2147483646 + 1
  return function()
    s = (s * 16807) % 2147483647
    return s
  end
end
push(helpers.runTest("ai_go : plateau vide 9x9, 81 coups plus la passe en dernier", function()
  local pos = position(goban(9))
  local coups = pos:coups()
  helpers.assertEqual(#coups, 82)
  helpers.assertEqual(coups[#coups], 0, "la passe est toujours en dernier")
  helpers.assertTrue(contient(coups, 41), "le tengen (5,5) est jouable")
  return helpers.assertTrue(contient(coups, 1), "la case (1,1) est jouable")
end))
push(helpers.runTest("ai_go : les suicides sont absents de la liste des coups", function()
  local entourages = {
    {
      joueur = 1,
      plateau = monter(9, {
        {
          4,
          5,
          2
        },
        {
          6,
          5,
          2
        },
        {
          5,
          4,
          2
        },
        {
          5,
          6,
          2
        }
      })
    },
    {
      joueur = 2,
      plateau = monter(9, {
        {
          4,
          5,
          1
        },
        {
          6,
          5,
          1
        },
        {
          5,
          4,
          1
        },
        {
          5,
          6,
          1
        }
      })
    }
  }
  for _index_0 = 1, #entourages do
    local e = entourages[_index_0]
    local coups = position(e.plateau, {
      joueur = e.joueur
    }):coups()
    helpers.assertFalse(contient(coups, 41), "le point (5,5) entoure est un suicide pour le camp " .. tostring(e.joueur))
  end
  local plateau2 = monter(9, {
    {
      5,
      4,
      1
    },
    {
      6,
      5,
      1
    },
    {
      5,
      6,
      1
    }
  })
  return helpers.assertTrue(contient(position(plateau2, {
    joueur = 2
  }):coups(), 41))
end))
push(helpers.runTest("ai_go : le coup de ko est absent quand la position a déjà été vue", function()
  local position_a = monter(9, {
    {
      5,
      5,
      2
    },
    {
      4,
      5,
      1
    },
    {
      6,
      5,
      1
    },
    {
      5,
      4,
      1
    },
    {
      4,
      6,
      2
    },
    {
      6,
      6,
      2
    },
    {
      5,
      7,
      2
    }
  })
  local position_b = monter(9, {
    {
      4,
      5,
      1
    },
    {
      6,
      5,
      1
    },
    {
      5,
      4,
      1
    },
    {
      5,
      6,
      1
    },
    {
      4,
      6,
      2
    },
    {
      6,
      6,
      2
    },
    {
      5,
      7,
      2
    }
  })
  local jeu = BgGo:commencer(9)
  jeu.plateau = position_a
  local vues = { }
  vues[jeu:cle()] = true
  local reprise = (5 - 1) * 9 + 5
  local avec_vues = position(position_b, {
    joueur = 2,
    vues = vues
  })
  local sans_vues = position(position_b, {
    joueur = 2
  })
  helpers.assertTrue(contient(sans_vues:coups(), reprise), "sans la position vue, la reprise est légale")
  helpers.assertFalse(contient(avec_vues:coups(), reprise), "la reprise qui recrée une position déjà vue est interdite")
  return helpers.assertEqual(#sans_vues:coups(), #avec_vues:coups() + 1)
end))
push(helpers.runTest("ai_go : le moteur prend une pierre blanche en atari", function()
  local liste = {
    {
      4,
      1,
      1
    },
    {
      4,
      2,
      1
    },
    {
      4,
      3,
      1
    },
    {
      4,
      4,
      1
    },
    {
      1,
      4,
      1
    },
    {
      2,
      4,
      1
    },
    {
      3,
      4,
      1
    }
  }
  liste[#liste + 1] = {
    3,
    1,
    1
  }
  liste[#liste + 1] = {
    1,
    3,
    1
  }
  liste[#liste + 1] = {
    1,
    1,
    2
  }
  liste[#liste + 1] = {
    2,
    1,
    2
  }
  liste[#liste + 1] = {
    1,
    2,
    2
  }
  liste[#liste + 1] = {
    9,
    1,
    2
  }
  liste[#liste + 1] = {
    1,
    9,
    2
  }
  liste[#liste + 1] = {
    9,
    9,
    2
  }
  liste[#liste + 1] = {
    5,
    9,
    2
  }
  local pos = position(monter(9, liste), {
    joueur = 1,
    graine = 4242
  })
  local coup = jouer_moteur(pos, 5, {
    horloge = horloge_fausse(8)
  })
  return helpers.assertEqual(coup, (2 - 1) * 9 + 2, "le moteur doit prendre en (2,2), il a rendu le coup " .. tostring(coup))
end))
push(helpers.runTest("ai_go : le moteur sauve son groupe en atari", function()
  local liste = {
    {
      1,
      1,
      1
    },
    {
      2,
      1,
      1
    },
    {
      1,
      2,
      1
    },
    {
      1,
      3,
      2
    },
    {
      3,
      1,
      2
    }
  }
  for y = 1, 4 do
    liste[#liste + 1] = {
      4,
      y,
      2
    }
  end
  for x = 1, 4 do
    liste[#liste + 1] = {
      x,
      4,
      2
    }
  end
  local pos = position(monter(9, liste), {
    joueur = 1,
    graine = 1337
  })
  local coup = jouer_moteur(pos, 5, {
    horloge = horloge_fausse(4)
  })
  return helpers.assertEqual(coup, (2 - 1) * 9 + 2, "le moteur doit jouer en (2,2), il a rendu le coup " .. tostring(coup))
end))
push(helpers.runTest("ai_go : vivant avec deux yeux, le moteur passe au lieu de remplir ses yeux", function()
  local plateau = tout_noir(5)
  plateau[2][2] = 0
  plateau[4][4] = 0
  local pos = position(plateau, {
    joueur = 1,
    graine = 5
  })
  local coups = pos:coups()
  helpers.assertEqual(#coups, 3, "les deux yeux et la passe")
  helpers.assertTrue(contient(coups, (2 - 1) * 5 + 2))
  helpers.assertTrue(contient(coups, (4 - 1) * 5 + 4))
  local coup = jouer_moteur(pos, 5, {
    iterations_max = 500
  })
  return helpers.assertEqual(coup, 0, "la surface est favorable : le moteur passe")
end))
push(helpers.runTest("ai_go : après la passe de l'adversaire, le moteur passe s'il mène", function()
  local plateau = tout_noir(5)
  plateau[2][2] = 0
  plateau[4][4] = 0
  local pos = position(plateau, {
    joueur = 1,
    graine = 5,
    adversaire_a_passe = true
  })
  return helpers.assertEqual(jouer_moteur(pos, 5, {
    iterations_max = 300
  }), 0)
end))
push(helpers.runTest("ai_go : le moteur ne passe pas si un groupe est en atari", function()
  local plateau = tout_noir(5)
  plateau[2][2] = 0
  plateau[4][5] = 2
  plateau[5][5] = 0
  local pos = position(plateau, {
    joueur = 1,
    graine = 5,
    adversaire_a_passe = true
  })
  local coup = jouer_moteur(pos, 5, {
    iterations_max = 800
  })
  helpers.assertNotEqual(coup, 0, "un blanc en atari interdit la passe")
  return helpers.assertTrue(contient(pos:coups(), coup), "le coup rendu reste légal")
end))
push(helpers.runTest("ai_go : sur des parties jouées avec bg_go, le coup rendu est toujours légal", function()
  local rnd = aleatoire(987654321)
  for partie = 1, 20 do
    local jeu = BgGo:commencer(9)
    for tour = 1, 60 do
      if rnd() % 16 == 0 then
        jeu:passer()
      else
        local x, y = coup_aleatoire(jeu, rnd)
        if x then
          jeu:placer(x, y)
        else
          jeu:passer()
        end
      end
      if tour % 10 == 0 then
        local cle_avant = jeu:cle()
        local pos = AiGo.depuis_jeu(jeu)
        pos.adversaire_a_passe = jeu.passes >= 1
        local coup = jouer_moteur(pos, 5, {
          iterations_max = 200
        })
        helpers.assertEqual(jeu:cle(), cle_avant, "le moteur ne doit pas modifier la partie")
        if coup ~= 0 then
          local cx, cy = pos:vers_xy(coup)
          helpers.assertTrue(cx and cy, "coordonnees invalides pour le coup " .. tostring(coup))
          local ok = jeu:verifier_coup(cx, cy)
          helpers.assertTrue(ok, "partie " .. tostring(partie) .. ", tour " .. tostring(tour) .. " : coup " .. tostring(coup) .. " (" .. tostring(cx) .. "," .. tostring(cy) .. ") illegal")
        end
      end
    end
    if jeu:deux_passes() then
      break
    end
  end
end))
push(helpers.runTest("ai_go : les niveaux donnent le budget de temps annoncé", function()
  local attendus = {
    300,
    500,
    800,
    1200,
    2000,
    3000,
    4500,
    6000,
    8000,
    10000
  }
  for niveau, t in ipairs(attendus) do
    helpers.assertEqual(AiGo.NIVEAUX[niveau].temps, t)
  end
end))
push(helpers.runTest("ai_go : `stop` puis `avancer 0` rend le meilleur coup", function()
  local pos = position(goban(9), {
    graine = 7
  })
  local m = AiGo.moteur(pos, 5, {
    iterations_max = 1e9
  })
  m:avancer(5)
  m.stop = true
  local fini, coup = m:avancer(0)
  helpers.assertTrue(fini, "la recherche s'arête sur `stop`")
  helpers.assertTrue(coup ~= nil, "un coup est rendu")
  if coup ~= 0 then
    helpers.assertTrue(contient(pos:coups(), coup), "le coup rendu par `stop` est légal (coup " .. tostring(coup) .. ")")
  end
  local fini2, coup2 = m:avancer(0)
  helpers.assertTrue(fini2)
  return helpers.assertEqual(coup2, coup)
end))
local parties = 3
local victoires = 0
local details = { }
push(helpers.runTest("ai_go : le moteur bat un joueur aléatoire sur 9x9", function()
  local rnd = aleatoire(20261015)
  for partie = 1, parties do
    local jeu = BgGo:commencer(9)
    local machine
    if partie % 2 == 1 then
      machine = 1
    else
      machine = 2
    end
    local coups_jeu = 0
    while not jeu:deux_passes() and coups_jeu < 120 do
      if jeu.joueur == machine then
        local pos = AiGo.depuis_jeu(jeu)
        pos.adversaire_a_passe = jeu.passes >= 1
        local coup = jouer_moteur(pos, 5, {
          iterations_max = 1000
        })
        if coup == 0 then
          jeu:passer()
        else
          local x, y = pos:vers_xy(coup)
          helpers.assertTrue(jeu:verifier_coup(x, y, "partie " .. tostring(partie) .. " : le moteur a joué un coup illégal (" .. tostring(x) .. "," .. tostring(y) .. ")"))
          jeu:placer(x, y)
        end
      else
        local x, y = coup_aleatoire(jeu, rnd)
        if x then
          jeu:placer(x, y)
        else
          jeu:passer()
        end
      end
      coups_jeu = coups_jeu + 1
    end
    local s = Score:score(jeu.plateau, 7.5)
    details[#details + 1] = "p" .. tostring(partie) .. " (machine " .. tostring(machine) .. ") : noir " .. tostring(s.noir) .. " / blanc " .. tostring(s.blanc) .. " apres " .. tostring(coups_jeu) .. " coups, vainqueur " .. tostring(s.vainqueur)
    if s.vainqueur == machine then
      victoires = victoires + 1
    end
  end
  print("\n  " .. tostring(concat(details, ' | ')))
  return helpers.assertTrue(victoires >= 2, "le moteur doit gagner au moins 2 parties sur " .. tostring(parties) .. " (" .. tostring(victoires) .. ")")
end))
push(helpers.runTest("ai_go : même graine et même budget donnent le même coup", function()
  local plateau = goban(9)
  for y = 1, 9 do
    for x = 1, 9 do
      if y >= 3 and y <= 7 and (x == y or x == 10 - y) then
        plateau[y][x] = 2
      end
    end
  end
  local a = jouer_moteur(position(plateau, {
    joueur = 1,
    graine = 99
  }), 5, {
    iterations_max = 800
  })
  local b = jouer_moteur(position(plateau, {
    joueur = 1,
    graine = 99
  }), 5, {
    iterations_max = 800
  })
  helpers.assertEqual(a, b, "deux recherches identiques doivent rendre le même coup")
  local c = jouer_moteur(position(plateau, {
    joueur = 1,
    graine = 1234
  }), 5, {
    iterations_max = 800
  })
  return helpers.assertTrue(contient(position(plateau, {
    joueur = 1
  }):coups(), c))
end))
local moteur_complet
moteur_complet = function(pos, niveau, options)
  local m = AiGo.moteur(pos, niveau, options)
  local fini, coup = false, nil
  while true do
    fini, coup = m:avancer(1e9)
    if fini then
      break
    end
  end
  helpers.assertTrue(coup ~= nil, "le moteur doit toujours rendre un coup")
  return m
end
local partie_en_cours
partie_en_cours = function(n)
  local plateau = goban(n)
  local liste = {
    {
      n - 1,
      n - 1,
      1
    },
    {
      n,
      n - 2,
      1
    },
    {
      n - 2,
      n - 1,
      1
    },
    {
      n - 1,
      n - 2,
      2
    },
    {
      2,
      2,
      2
    },
    {
      2,
      3,
      2
    },
    {
      3,
      2,
      2
    }
  }
  for _index_0 = 1, #liste do
    local _des_0 = liste[_index_0]
    local x, y, c
    x, y, c = _des_0[1], _des_0[2], _des_0[3]
    plateau[y][x] = c
  end
  return plateau
end
local verifier_legal
verifier_legal = function(plateau, coup, etiquette)
  helpers.assertTrue(coup ~= 0, tostring(etiquette) .. " : le moteur doit rendre un coup, pas la passe")
  local taille = #plateau
  local jeu = BgGo:commencer(taille)
  jeu.plateau = plateau
  local x, y = (coup - 1) % taille + 1, floor((coup - 1) / taille) + 1
  return helpers.assertTrue(jeu:verifier_coup(x, y, tostring(etiquette) .. " : coup " .. tostring(coup) .. " (" .. tostring(x) .. "," .. tostring(y) .. ") refusé par bg_go"))
end
push(helpers.runTest("ai_go : le plafond de noeuds est exporté et vaut 200000", function()
  return helpers.assertEqual(AiGo.NOEUDS_MAX, 200000)
end))
push(helpers.runTest("ai_go : un plafond minuscule borne l'arbre et rend un coup légal", function()
  local plateau = partie_en_cours(9)
  local pos = position(plateau, {
    joueur = 1,
    graine = 31337
  })
  local m = moteur_complet(pos, 5, {
    iterations_max = 400,
    noeuds_max = 50
  })
  helpers.assertTrue(m.noeuds <= 50, "l'arbre doit rester sous le plafond (il en a " .. tostring(m.noeuds) .. ")")
  helpers.assertTrue(m.iterations >= 400, "le budget de simulations doit être respecté (" .. tostring(m.iterations) .. ")")
  return verifier_legal(plateau, m.meilleur, "plafond 50")
end))
push(helpers.runTest("ai_go : plafond atteint dès la racine, le moteur rend quand même un coup", function()
  local plateau = partie_en_cours(9)
  local pos = position(plateau, {
    joueur = 1,
    graine = 4242
  })
  local m = moteur_complet(pos, 5, {
    iterations_max = 50,
    noeuds_max = 1
  })
  helpers.assertTrue(m.noeuds <= 1, "aucun nœud ne doit être créé (" .. tostring(m.noeuds) .. ")")
  return verifier_legal(plateau, m.meilleur, "plafond 1")
end))
push(helpers.runTest("ai_go : deux recherches successives ne se polluent pas", function()
  local p9 = partie_en_cours(9)
  local m9 = moteur_complet(position(p9, {
    joueur = 1,
    graine = 555
  }), 5, {
    iterations_max = 200,
    noeuds_max = 2000
  })
  helpers.assertTrue(m9.noeuds > 1, "la première recherche a bien construit un arbre")
  local p13 = partie_en_cours(13)
  local pos13 = position(p13, {
    joueur = 1,
    graine = 555
  })
  local m13 = AiGo.moteur(pos13, 5, {
    iterations_max = 300
  })
  helpers.assertEqual(m13.noeuds, 1, "la seconde recherche repart d'un arbre vide (noeuds = " .. tostring(m13.noeuds) .. ")")
  local fini, coup = false, nil
  while true do
    fini, coup = m13:avancer(1e9)
    if fini then
      break
    end
  end
  helpers.assertTrue(m13.noeuds < AiGo.NOEUDS_MAX, "13x13 : l'arbre de la seconde recherche reste sous le plafond (" .. tostring(m13.noeuds) .. ")")
  verifier_legal(p13, coup, "13x13")
  local m9b = AiGo.moteur(position(p9, {
    joueur = 1,
    graine = 555
  }), 5, {
    iterations_max = 10
  })
  return helpers.assertEqual(m9b.noeuds, 1, "une troisième recherche repart encore d'un arbre vide (" .. tostring(m9b.noeuds) .. ")")
end))
push(helpers.runTest("ai_go : 19x19, le plafond par défaut borne l'arbre et reste rapide", function()
  local plateau = goban(19)
  local pos = position(plateau, {
    joueur = 1,
    graine = 20261015
  })
  local t0 = os.clock()
  local m = moteur_complet(pos, 5, {
    iterations_max = 300
  })
  local duree = os.clock() - t0
  helpers.assertTrue(m.noeuds <= AiGo.NOEUDS_MAX, "l'arbre doit rester sous le plafond par défaut (il en a " .. tostring(m.noeuds) .. ")")
  helpers.assertTrue(duree < 120, "300 simulations en 19x19 doivent rester rapides (" .. tostring(math.floor(duree)) .. " s)")
  print(("\n  19x19 : " .. tostring(m.iterations) .. " simulations, " .. tostring(m.noeuds) .. " nœuds, ") .. tostring(math.floor(duree * 1000)) .. " ms (plafond " .. tostring(AiGo.NOEUDS_MAX) .. ")")
  return verifier_legal(plateau, m.meilleur, "19x19")
end))
local plateau_mortes
plateau_mortes = function()
  local plateau = goban(9)
  for _, c in ipairs({
    {
      1,
      2
    },
    {
      2,
      1
    },
    {
      2,
      2
    },
    {
      1,
      3
    },
    {
      3,
      3
    },
    {
      3,
      2
    }
  }) do
    plateau[c[2]][c[1]] = 2
  end
  plateau[2][2] = 1
  for _, c in ipairs({
    {
      5,
      4
    },
    {
      4,
      5
    },
    {
      5,
      5
    },
    {
      5,
      6
    },
    {
      6,
      5
    }
  }) do
    plateau[c[2]][c[1]] = 1
  end
  return plateau
end
local position_mortes
position_mortes = function(plateau, graine)
  return AiGo.nouveau({
    taille = 9,
    plateau = plateau,
    joueur = 1,
    komi = 7.5,
    graine = graine
  })
end
local liste
liste = function(m)
  local sortie = { }
  for _, c in ipairs(m) do
    sortie[#sortie + 1] = tostring(c[1]) .. "," .. tostring(c[2])
  end
  table.sort(sortie)
  return sortie
end
push(helpers.runTest("ai_go :AiGo.mortes marque la pierre NOIRE entouree, pas le groupe vivant", function()
  local plateau = plateau_mortes()
  local m = AiGo.mortes(position_mortes(plateau, 20261016), 40)
  local l = liste(m)
  helpers.assertEqual(#l, 1, "une seule pierre estimee morte (" .. tostring(concat(l, ' ')) .. ")")
  helpers.assertEqual(l[1], "2,2", "la pierre noire entouree de blanc")
  return helpers.assertEqual(plateau[2][2], 1, "la pierre est toujours la")
end))
push(helpers.runTest("ai_go :AiGo.mortes est DETERMINISTE (graine fixe)", function()
  local plateau = plateau_mortes()
  local p = position_mortes(plateau, 20261016)
  local l1 = liste(AiGo.mortes(p, 40))
  local l2 = liste(AiGo.mortes(p, 40))
  helpers.assertEqual(concat(l1, ","), concat(l2, ","), "meme graine, memes fins de partie, meme resultat")
  local q = AiGo.nouveau({
    taille = 9,
    plateau = plateau,
    joueur = 1,
    komi = 7.5
  })
  return helpers.assertEqual(concat(liste(AiGo.mortes(q, 40)), ","), concat(l1, ","), "sans graine explicite, meme resultat")
end))
push(helpers.runTest("ai_go :AiGo.mortes est ROBUSTE aux graines et au nombre de simulations", function()
  local plateau = plateau_mortes()
  for _, graine in ipairs({
    1,
    2,
    42,
    777,
    987654
  }) do
    for _, n in ipairs({
      20,
      40,
      60
    }) do
      local l = liste(AiGo.mortes(position_mortes(plateau, graine), n))
      helpers.assertEqual(concat(l, ","), "2,2", "graine " .. tostring(graine) .. ", " .. tostring(n) .. " simulations : " .. tostring(concat(l, ' ')) .. " (seuil " .. tostring(AiGo.SEUIL_MORT) .. ")")
    end
  end
end))
push(helpers.runTest("ai_go :AiGo.mortes rend une liste exploitable par Score.score", function()
  local plateau = plateau_mortes()
  local m = AiGo.mortes(position_mortes(plateau, 20261016), 40)
  local avant = Score:score(plateau, 7.5)
  local apres = Score:score(plateau, 7.5, m)
  return helpers.assertEqual(apres.noir, avant.noir - 1, "la pierre estimee morte sort du decompte chinois (" .. tostring(avant.noir) .. " -> " .. tostring(apres.noir) .. ")")
end))
push(helpers.runTest("ai_go :AiGo.mortes tolere un goban vide et un nombre aberrant", function()
  local vide = goban(9)
  helpers.assertEqual(#AiGo.mortes(position_mortes(vide, 1), 10), 0, "goban vide : rien a marquer")
  helpers.assertEqual(#AiGo.mortes(position_mortes(plateau_mortes(), 1), 0), 1, "zero simulation : on prend la majorite des groupes (0/1 = mort)")
  return helpers.assertEqual(#AiGo.mortes(position_mortes(plateau_mortes(), 1), -3), 1, "nombre negatif : ramene a 1")
end))
if not helpers.report(results) then
  os.exit(1)
end
return print("All tests passed")
