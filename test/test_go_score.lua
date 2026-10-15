local helpers = require("test.helpers")
local concat
concat = table.concat
local Score = require("bg_go_score")
local results = { }
local push
push = function(v)
  results[#results + 1] = v
end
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
push(helpers.runTest("go_score : plateau vide, tout est dame, le komi 7,5 donne la victoire au blanc", function()
  local plateau = goban(9)
  local s = Score:score(plateau)
  helpers.assertEqual(s.pierres_noir, 0)
  helpers.assertEqual(s.pierres_blanc, 0)
  helpers.assertEqual(s.territoire_noir, 0, "la region vide n'est a personne")
  helpers.assertEqual(s.territoire_blanc, 0)
  helpers.assertEqual(s.noir, 0)
  helpers.assertEqual(s.blanc, 7.5, "komi par defaut de 7,5")
  return helpers.assertEqual(s.vainqueur, 2, "le blanc gagne de 7,5")
end))
push(helpers.runTest("go_score : 9x9, le noir tient un côté (9 pierres + 72 points)", function()
  local liste = { }
  for y = 1, 9 do
    liste[#liste + 1] = {
      9,
      y,
      1
    }
  end
  local plateau = monter(9, liste)
  local s = Score:score(plateau)
  helpers.assertEqual(s.pierres_noir, 9)
  helpers.assertEqual(s.pierres_blanc, 0)
  helpers.assertEqual(s.territoire_noir, 72, "72 cases vides bordées par le seul noir")
  helpers.assertEqual(s.territoire_blanc, 0)
  helpers.assertEqual(s.noir, 81, "9 + 72")
  helpers.assertEqual(s.blanc, 7.5)
  return helpers.assertEqual(s.vainqueur, 1, "le noir gagne de 73,5")
end))
push(helpers.runTest("go_score : mêmes colonnes en 13 et 19 (n et n x (n-1))", function()
  local _list_0 = {
    13,
    19
  }
  for _index_0 = 1, #_list_0 do
    local taille = _list_0[_index_0]
    local liste = { }
    for y = 1, taille do
      liste[#liste + 1] = {
        taille,
        y,
        1
      }
    end
    local s = Score:score(monter(taille, liste))
    helpers.assertEqual(s.pierres_noir, taille)
    helpers.assertEqual(s.territoire_noir, taille * (taille - 1))
    helpers.assertEqual(s.noir, taille * taille, "tout le goban est noir")
    helpers.assertEqual(s.blanc, 7.5)
  end
end))
push(helpers.runTest("go_score : région bordée par les deux couleurs = dame", function()
  local plateau = monter(9, {
    {
      1,
      1,
      1
    },
    {
      9,
      9,
      2
    }
  })
  local regions = Score:regions(plateau)
  helpers.assertEqual(#regions, 1, "une seule région vide")
  helpers.assertEqual(#regions[1].cases, 79)
  helpers.assertEqual(regions[1].bordure[1], true, "bordée par du noir")
  helpers.assertEqual(regions[1].bordure[2], true, "bordée par du blanc")
  local s = Score:score(plateau)
  helpers.assertEqual(s.pierres_noir, 1)
  helpers.assertEqual(s.pierres_blanc, 1)
  helpers.assertEqual(s.territoire_noir, 0)
  helpers.assertEqual(s.territoire_blanc, 0)
  helpers.assertEqual(s.noir, 1)
  helpers.assertEqual(s.blanc, 8.5, "1 pierre + 7,5 de komi")
  return helpers.assertEqual(s.vainqueur, 2)
end))
push(helpers.runTest("go_score : seki simple, seule la région exclusive est comptée", function()
  local plateau = monter(9, {
    {
      2,
      3,
      1
    },
    {
      4,
      3,
      1
    },
    {
      3,
      2,
      1
    },
    {
      3,
      4,
      1
    },
    {
      1,
      8,
      1
    },
    {
      6,
      7,
      2
    },
    {
      8,
      7,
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
      2,
      9,
      2
    }
  })
  local regions = Score:regions(plateau)
  local petites = 0
  local exclusives = 0
  for _index_0 = 1, #regions do
    local _continue_0 = false
    repeat
      local r = regions[_index_0]
      if not (#r.cases == 1) then
        _continue_0 = true
        break
      end
      petites = petites + 1
      if r.bordure[1] ~= r.bordure[2] then
        exclusives = exclusives + 1
      end
      _continue_0 = true
    until true
    if not _continue_0 then
      break
    end
  end
  helpers.assertEqual(petites, 3, "trois regions fermees d'une case")
  helpers.assertEqual(#regions, 4, "les trois enceintes plus le grand reste")
  helpers.assertEqual(exclusives, 2, "deux regions exclusives, une dame")
  local s = Score:score(plateau)
  helpers.assertEqual(s.pierres_noir, 5)
  helpers.assertEqual(s.pierres_blanc, 5)
  helpers.assertEqual(s.territoire_noir, 1)
  helpers.assertEqual(s.territoire_blanc, 1)
  helpers.assertEqual(s.noir, 6, "5 pierres + 1 point")
  helpers.assertEqual(s.blanc, 13.5, "5 pierres + 1 point + 7,5")
  return helpers.assertEqual(s.vainqueur, 2)
end))
local cote_noir
cote_noir = function()
  local liste = { }
  for y = 1, 9 do
    liste[#liste + 1] = {
      9,
      y,
      1
    }
  end
  return liste
end
push(helpers.runTest("go_score : pierres blanches vivantes dans le territoire noir rendent la région neutre", function()
  local liste = cote_noir()
  liste[#liste + 1] = {
    7,
    3,
    2
  }
  liste[#liste + 1] = {
    7,
    4,
    2
  }
  local s = Score:score(monter(9, liste))
  helpers.assertEqual(s.pierres_noir, 9)
  helpers.assertEqual(s.pierres_blanc, 2)
  helpers.assertEqual(s.territoire_noir, 0, "la région touche aussi le blanc")
  helpers.assertEqual(s.territoire_blanc, 0)
  helpers.assertEqual(s.noir, 9)
  return helpers.assertEqual(s.blanc, 9.5)
end))
push(helpers.runTest("go_score : pierres mortes retirées, leurs cases deviennent du territoire noir", function()
  local liste = cote_noir()
  liste[#liste + 1] = {
    7,
    3,
    2
  }
  liste[#liste + 1] = {
    7,
    4,
    2
  }
  local plateau = monter(9, liste)
  local morts = {
    {
      7,
      3
    },
    {
      7,
      4
    }
  }
  local copie = Score:sans_morts(plateau, morts)
  helpers.assertEqual(copie[3][7], 0, "la pierre morte est retirée")
  helpers.assertEqual(copie[4][7], 0)
  helpers.assertEqual(copie[9][9], 1, "les pierres vivantes restent")
  helpers.assertEqual(#copie[3], 9)
  local s = Score:score(plateau, 7.5, morts)
  helpers.assertEqual(s.pierres_noir, 9)
  helpers.assertEqual(s.pierres_blanc, 0, "les pierres mortes ne comptent pas")
  helpers.assertEqual(s.territoire_noir, 72, "les 2 cases rendues Integrent le territoire")
  helpers.assertEqual(s.territoire_blanc, 0)
  helpers.assertEqual(s.noir, 81)
  helpers.assertEqual(s.blanc, 7.5)
  return helpers.assertEqual(s.vainqueur, 1)
end))
push(helpers.runTest("go_score : sans_morts ne modifie pas le plateau passe en argument", function()
  local liste = cote_noir()
  liste[#liste + 1] = {
    7,
    3,
    2
  }
  local plateau = monter(9, liste)
  local avant = goban(9)
  for y = 1, 9 do
    for x = 1, 9 do
      avant[y][x] = plateau[y][x]
    end
  end
  Score:score(plateau, 7.5, {
    {
      7,
      3
    },
    {
      7,
      4
    }
  })
  for y = 1, 9 do
    for x = 1, 9 do
      helpers.assertEqual(plateau[y][x], avant[y][x], "case " .. tostring(x) .. "," .. tostring(y) .. " inchangee")
    end
  end
  Score:sans_morts(plateau, {
    {
      7,
      3
    },
    {
      7,
      4
    }
  })
  helpers.assertEqual(plateau[3][7], 2, "l'argument est intact apres sans_morts")
  helpers.assertEqual(#plateau[3], 9, "les lignes gardent leur taille")
  local sans = Score:sans_morts(plateau)
  helpers.assertEqual(sans[3][7], 2, "sans liste de morts, rien n'est retire")
  return helpers.assertFalse(sans == plateau, "sans_morts renvoie bien une copie")
end))
push(helpers.runTest("go_score : komi entier donnant l'égalité, vainqueur 0", function()
  local liste = { }
  for y = 1, 9 do
    liste[#liste + 1] = {
      9,
      y,
      1
    }
  end
  local plateau = monter(9, liste)
  local s = Score:score(plateau, 81)
  helpers.assertEqual(s.pierres_noir, 9)
  helpers.assertEqual(s.territoire_noir, 72)
  helpers.assertEqual(s.territoire_blanc, 0)
  helpers.assertEqual(s.noir, 81)
  helpers.assertEqual(s.blanc, 81, "komi entier de 81")
  helpers.assertEqual(s.vainqueur, 0, "égalité")
  s = Score:score(plateau, 81.5)
  helpers.assertEqual(s.blanc, 81.5)
  helpers.assertEqual(s.vainqueur, 2)
  s = Score:score(plateau, 0)
  return helpers.assertEqual(s.vainqueur, 1, "sans komi, le noir gagne")
end))
push(helpers.runTest("go_score : une pierre isolée en bord de goban prend toute la région", function()
  local plateau = monter(9, {
    {
      1,
      1,
      1
    }
  })
  local s = Score:score(plateau)
  helpers.assertEqual(s.pierres_noir, 1)
  helpers.assertEqual(s.territoire_noir, 80)
  helpers.assertEqual(s.noir, 81)
  helpers.assertEqual(s.blanc, 7.5)
  return helpers.assertEqual(s.vainqueur, 1)
end))
push(helpers.runTest("go_score : komi par defaut de 7,5 sur les trois tailles", function()
  local _list_0 = {
    9,
    13,
    19
  }
  for _index_0 = 1, #_list_0 do
    local taille = _list_0[_index_0]
    local s = Score:score(goban(taille))
    helpers.assertEqual(s.noir, 0, tostring(taille) .. " : le noir n'a rien")
    helpers.assertEqual(s.blanc, 7.5, tostring(taille) .. " : komi de 7,5 par defaut")
    helpers.assertEqual(s.blanc - s.pierres_blanc - s.territoire_blanc, 7.5)
    helpers.assertEqual(s.vainqueur, 2)
  end
end))
push(helpers.runTest("go_score : le komi s'ajoute au blanc, jamais au noir", function()
  local _list_0 = {
    0,
    0.5,
    7.5,
    9
  }
  for _index_0 = 1, #_list_0 do
    local komi = _list_0[_index_0]
    local plateau = monter(9, {
      {
        1,
        1,
        1
      },
      {
        9,
        9,
        2
      }
    })
    local s = Score:score(plateau, komi)
    helpers.assertEqual(s.noir, 1, "le score du noir ne depend pas du komi")
    helpers.assertEqual(s.blanc, 1 + komi)
  end
end))
push(helpers.runTest("go_score : le vainqueur suit les totaux", function()
  local plateau_noir = monter(9, {
    {
      1,
      1,
      1
    }
  })
  local plateau_blanc = monter(9, {
    {
      1,
      1,
      2
    }
  })
  helpers.assertEqual((Score:score(plateau_noir, 0)).vainqueur, 1)
  return helpers.assertEqual((Score:score(plateau_blanc, 0)).vainqueur, 2)
end))
push(helpers.runTest("go_score : regions renvoie les cases et la bordure de chacune", function()
  local plateau = monter(9, {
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
      4,
      3,
      1
    },
    {
      4,
      5,
      1
    }
  })
  local regions = Score:regions(plateau)
  helpers.assertEqual(#regions, 2, "l'enceinte et le grand reste")
  local trouvee = nil
  for _index_0 = 1, #regions do
    local r = regions[_index_0]
    if #r.cases == 1 and r.cases[1][1] == 4 and r.cases[1][2] == 4 then
      trouvee = r
    end
  end
  helpers.assertTrue(trouvee ~= nil, "la case enclosee est une region a part entiere")
  helpers.assertEqual(trouvee.bordure[1], true)
  helpers.assertEqual(trouvee.bordure[2], false, "aucune pierre blanche autour")
  for _index_0 = 1, #regions do
    local r = regions[_index_0]
    local _list_0 = r.cases
    for _index_1 = 1, #_list_0 do
      local _des_0 = _list_0[_index_1]
      local x, y
      x, y = _des_0[1], _des_0[2]
      helpers.assertEqual(plateau[y][x], 0, "les regions ne contiennent que du vide")
    end
  end
end))
push(helpers.runTest("go_score : la bordure d'une region touche toutes les pierres voisines", function()
  local plateau = monter(9, {
    {
      5,
      5,
      2
    }
  })
  local regions = Score:regions(plateau)
  helpers.assertEqual(#regions, 1)
  helpers.assertEqual(#regions[1].cases, 80)
  helpers.assertEqual(regions[1].bordure[1], false, "aucune pierre noire")
  return helpers.assertEqual(regions[1].bordure[2], true)
end))
push(helpers.runTest("go_score : les regions de deux plateaux de tailles differentes se comptent juste", function()
  local _list_0 = {
    9,
    13,
    19
  }
  for _index_0 = 1, #_list_0 do
    local taille = _list_0[_index_0]
    local total = 0
    local _list_1 = Score:regions(goban(taille))
    for _index_1 = 1, #_list_1 do
      local r = _list_1[_index_1]
      total = total + #r.cases
    end
    helpers.assertEqual(total, taille * taille, tostring(taille) .. " : toutes les cases vides")
  end
end))
if not helpers.report(results) then
  os.exit(1)
end
return print("All tests passed")
