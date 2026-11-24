local helpers = require("test.helpers")
local Latrunculorum = require("ai_latrunculorum")
local Recherche = require("bg_search")
local Adversaire = require("adversaire")
local FauxUIManager = require("test.faux_uimanager")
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
    if c.type == "retrait" then
      return "r" .. tostring(c.x) .. "," .. tostring(c.y)
    else
      local parts = {
        tostring(c.depart[1]) .. "," .. tostring(c.depart[2])
      }
      local _list_0 = c.chemin
      for _index_0 = 1, #_list_0 do
        local s = _list_0[_index_0]
        parts[#parts + 1] = tostring(s[1]) .. "," .. tostring(s[2])
      end
      return concat(parts, ">")
    end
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
local arrivee
arrivee = function(c)
  local d = c.chemin[#c.chemin]
  return {
    d[1],
    d[2]
  }
end
push(helpers.runTest("latrunculorum : pas simple d'une case vers une case vide (Regulae Motionum)", function()
  local j = construire({
    {
      4,
      4,
      1
    },
    {
      4,
      3,
      0
    },
    {
      4,
      5,
      0
    },
    {
      4,
      6,
      2
    },
    {
      1,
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
  local _list_0 = {
    {
      4,
      5
    },
    {
      4,
      3
    }
  }
  for _index_0 = 1, #_list_0 do
    local a = _list_0[_index_0]
    local c = trouver(coups, {
      4,
      4
    }, a)
    helpers.assertTrue(c ~= nil, "le pas simple vers " .. tostring(a[1]) .. "," .. tostring(a[2]) .. " doit exister : " .. tostring(liste_cles(coups)))
    helpers.assertEqual(#c.chemin, 1, "un chemin d'UNE seule case")
  end
  helpers.assertTrue(trouver(coups, {
    4,
    4
  }, {
    4,
    6
  }) == nil, "pas de pas sur une case occupée : " .. tostring(liste_cles(coups)))
  helpers.assertTrue(trouver(coups, {
    4,
    4
  }, {
    6,
    4
  }) == nil, "jamais de déplacement de plus d'une case : " .. tostring(liste_cles(coups)))
  local j2 = construire({
    {
      4,
      4,
      1
    },
    {
      4,
      5,
      4
    },
    {
      1,
      1,
      2
    },
    {
      8,
      8,
      2
    }
  }, 1)
  return helpers.assertTrue(trouver(j2:coups(), {
    4,
    4
  }, {
    4,
    5
  }) == nil, "une pièce marquée n'est pas une case vide")
end))
push(helpers.runTest("latrunculorum : saut simple par-dessus une pièce amie (Regulae Motionum)", function()
  local j = construire({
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
      3,
      1,
      0
    },
    {
      7,
      7,
      2
    },
    {
      8,
      8,
      2
    }
  }, 1)
  local coups = j:coups()
  local c = trouver(coups, {
    1,
    1
  }, {
    3,
    1
  })
  helpers.assertTrue(c ~= nil, "le saut (1,1)->(3,1) doit exister : " .. tostring(liste_cles(coups)))
  helpers.assertEqual(#c.chemin, 1, "un coup = un saut simple, chemin d'une case")
  helpers.assertTrue(trouver(coups, {
    1,
    1
  }, {
    2,
    1
  }) == nil, "pas de pas simple sur la pièce sauté")
  j:jouer(c)
  helpers.assertEqual(j.b[idx(2, 1)], 1, "la pièce par-dessus laquelle on saute reste en jeu")
  helpers.assertEqual(j.b[idx(1, 1)], 0, "case de départ libérée")
  helpers.assertEqual(j.b[idx(3, 1)], 1, "la pièce atterrit de l'autre côté")
  local _list_0 = j:coups()
  for _index_0 = 1, #_list_0 do
    local t = _list_0[_index_0]
    helpers.assertFalse(t.type == "tour" and t.depart[1] == 3 and t.depart[2] == 1 and arrivee(t)[1] == 1 and arrivee(t)[2] == 1, "pas d'enchaînement de sauts")
  end
  local j2 = construire({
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
      3,
      1,
      0
    },
    {
      7,
      7,
      1
    },
    {
      8,
      8,
      2
    }
  }, 1)
  return helpers.assertTrue(trouver(j2:coups(), {
    1,
    1
  }, {
    3,
    1
  }) == nil, "on ne saute jamais un adversaire : " .. tostring(liste_cles(j2:coups())))
end))
push(helpers.runTest("latrunculorum : saut refusé si l'arrivée est occupée ou s'il y a deux pièces (Regulae Motionum)", function()
  local j = construire({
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
      3,
      1,
      2
    },
    {
      7,
      7,
      1
    },
    {
      8,
      8,
      2
    }
  }, 1)
  helpers.assertTrue(trouver(j:coups(), {
    1,
    1
  }, {
    3,
    1
  }) == nil, "saut refusé si la case d'arrivée est occupée : " .. tostring(liste_cles(j:coups())))
  local j2 = construire({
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
      3,
      1,
      1
    },
    {
      4,
      1,
      0
    },
    {
      7,
      7,
      1
    },
    {
      8,
      8,
      2
    }
  }, 1)
  helpers.assertTrue(trouver(j2:coups(), {
    1,
    1
  }, {
    4,
    1
  }) == nil, "jamais de saut par-dessus deux pièces : " .. tostring(liste_cles(j2:coups())))
  local j3 = construire({
    {
      1,
      1,
      1
    },
    {
      2,
      1,
      3
    },
    {
      3,
      1,
      0
    },
    {
      7,
      7,
      1
    },
    {
      8,
      8,
      2
    }
  }, 1)
  helpers.assertTrue(trouver(j3:coups(), {
    1,
    1
  }, {
    3,
    1
  }) == nil, "on ne saute pas une pièce marquée : " .. tostring(liste_cles(j3:coups())))
  local j4 = construire({
    {
      3,
      4,
      1
    },
    {
      4,
      4,
      4
    },
    {
      5,
      4,
      0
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
    },
    {
      1,
      1,
      1
    },
    {
      8,
      8,
      2
    }
  }, 1)
  j4.src[idx(4, 4)] = "e"
  j4:liberer()
  helpers.assertEqual(j4.b[idx(4, 4)], 4, "le noir (4,4) reste marqué (son encerclement tient)")
  helpers.assertTrue(trouver(j4:coups(), {
    3,
    4
  }, {
    5,
    4
  }) == nil, "on ne saute pas une pièce marquée : " .. tostring(liste_cles(j4:coups())))
  local erreur = pcall(function()
    return j4:jouer({
      type = "tour",
      depart = {
        3,
        4
      },
      chemin = {
        {
          5,
          4
        }
      }
    })
  end)
  helpers.assertFalse(erreur, "jouer un saut au-dessus d'une pièce marquée doit échouer")
  local erreur2 = pcall(function()
    return j4:jouer({
      type = "tour",
      depart = {
        4,
        4
      },
      chemin = {
        {
          5,
          4
        }
      }
    })
  end)
  return helpers.assertFalse(erreur2, "jouer depuis une pièce marquée doit échouer")
end))
push(helpers.runTest("latrunculorum : pièce marquée immobile (Figurinae Captae Immobiles)", function()
  local j = construire({
    {
      2,
      1,
      4
    },
    {
      2,
      2,
      1
    },
    {
      2,
      3,
      0
    },
    {
      1,
      1,
      1
    },
    {
      8,
      8,
      2
    }
  }, 1)
  helpers.assertTrue(trouver(j:coups(), {
    2,
    2
  }, {
    2,
    3
  }) ~= nil, "le pas simple reste possible")
  local _list_0 = j:coups()
  for _index_0 = 1, #_list_0 do
    local c = _list_0[_index_0]
    if c.type == "tour" then
      helpers.assertFalse(c.depart[1] == 2 and c.depart[2] == 1, "la pièce marquée (2,1) ne peut pas partir : " .. tostring(cle_coup(c)))
    end
  end
  local j2 = construire({
    {
      2,
      1,
      4
    },
    {
      2,
      2,
      1
    },
    {
      1,
      2,
      0
    },
    {
      7,
      7,
      1
    },
    {
      8,
      8,
      2
    }
  }, 1)
  helpers.assertTrue(trouver(j2:coups(), {
    2,
    2
  }, {
    2,
    1
  }) == nil, "destination marquée interdite")
  return helpers.assertTrue(trouver(j2:coups(), {
    1,
    2
  }, {
    2,
    2
  }) == nil, "une pièce marquée n'est pas une case libre")
end))
push(helpers.runTest("latrunculorum : capture par sandwich horizontal (Regulae Capturae)", function()
  local j = construire({
    {
      4,
      1,
      1
    },
    {
      4,
      3,
      2
    },
    {
      4,
      4,
      1
    },
    {
      1,
      1,
      1
    },
    {
      8,
      8,
      2
    }
  }, 1)
  local c = trouver(j:coups(), {
    4,
    1
  }, {
    4,
    2
  })
  helpers.assertTrue(c ~= nil, "le pas simple (4,1)->(4,2) doit exister : " .. tostring(liste_cles(j:coups())))
  j:jouer(c)
  helpers.assertEqual(j.b[idx(4, 3)], 4, "le noir (4,3) est marqué (4) mais pas encore retiré")
  helpers.assertEqual(j.trait, 2, "trait du joueur 2")
  helpers.assertEqual(j.src[idx(4, 3)], "e", "marque fraîche « e »")
  return helpers.assertEqual(#j:pieces_a_retirer(), 0, "rien à retirer au 1er tour du noir (la marque est fraîche)")
end))
push(helpers.runTest("latrunculorum : capture par sandwich vertical (Regulae Capturae)", function()
  local j = construire({
    {
      6,
      5,
      1
    },
    {
      6,
      3,
      2
    },
    {
      6,
      2,
      1
    },
    {
      1,
      1,
      1
    },
    {
      8,
      8,
      2
    }
  }, 1)
  local c = trouver(j:coups(), {
    6,
    5
  }, {
    6,
    4
  })
  helpers.assertTrue(c ~= nil, "le pas simple (6,5)->(6,4) doit exister : " .. tostring(liste_cles(j:coups())))
  j:jouer(c)
  return helpers.assertEqual(j.b[idx(6, 3)], 4, "le noir (6,3) est marqué (4)")
end))
push(helpers.runTest("latrunculorum : capture en coin (Regulae Capturae)", function()
  local j = construire({
    {
      2,
      2,
      1
    },
    {
      1,
      2,
      1
    },
    {
      1,
      1,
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
  }, 1)
  local c = trouver(j:coups(), {
    2,
    2
  }, {
    2,
    1
  })
  helpers.assertTrue(c ~= nil, "le pas simple (2,2)->(2,1) doit exister : " .. tostring(liste_cles(j:coups())))
  j:jouer(c)
  return helpers.assertEqual(j.b[idx(1, 1)], 4, "le coin (1,1) est marqué (4)")
end))
push(helpers.runTest("latrunculorum : une pièce marquée ne peut pas être prise en sandwich (Regulae Capturae)", function()
  local j = construire({
    {
      3,
      2,
      1
    },
    {
      1,
      3,
      1
    },
    {
      2,
      3,
      4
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
  }, 1)
  local c = trouver(j:coups(), {
    3,
    2
  }, {
    3,
    3
  })
  helpers.assertTrue(c ~= nil, "le pas simple (3,2)->(3,3) doit exister : " .. tostring(liste_cles(j:coups())))
  j:jouer(c)
  helpers.assertEqual(j.b[idx(2, 3)], 4, "la pièce marquée reste marquée (elle ne bouge pas)")
  return helpers.assertEqual(#j:pieces_a_retirer(), 0, "marque fraîche : le joueur 2 ne la retire pas à son 1er tour")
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
push(helpers.runTest("latrunculorum : aucune capture obligatoire (Regulae Motionum)", function()
  local j = construire({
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
      3,
      1,
      0
    },
    {
      1,
      2,
      0
    },
    {
      2,
      2,
      0
    },
    {
      7,
      7,
      2
    },
    {
      8,
      8,
      2
    }
  }, 1)
  local coups = j:coups()
  helpers.assertTrue(trouver(coups, {
    1,
    1
  }, {
    1,
    2
  }) ~= nil, "pas simple encore jouable malgré le saut")
  helpers.assertTrue(trouver(coups, {
    1,
    1
  }, {
    3,
    1
  }) ~= nil, "le saut reste jouable")
  helpers.assertTrue(#coups > 3, "aucune capture forcée : " .. tostring(liste_cles(coups)))
  local j2 = construire({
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
      3,
      1,
      0
    },
    {
      1,
      2,
      0
    },
    {
      7,
      7,
      1
    },
    {
      8,
      8,
      2
    }
  }, 1)
  local _list_0 = j2:coups()
  for _index_0 = 1, #_list_0 do
    local c = _list_0[_index_0]
    helpers.assertEqual(#c.chemin, 1, "tout coup a un chemin d'une case")
  end
  return helpers.assertTrue(trouver(j2:coups(), {
    1,
    1
  }, {
    1,
    2
  }) ~= nil, "pas de capture forcée là où un saut adverse existe")
end))
push(helpers.runTest("latrunculorum : retrait différé au 2e tour du propriétaire (Remotio Figurinarum Captarum)", function()
  local j = construire({
    {
      4,
      1,
      1
    },
    {
      4,
      3,
      2
    },
    {
      4,
      4,
      1
    },
    {
      1,
      1,
      1
    },
    {
      8,
      8,
      2
    }
  }, 1)
  j:jouer(trouver(j:coups(), {
    4,
    1
  }, {
    4,
    2
  }))
  helpers.assertEqual(j.b[idx(4, 3)], 4, "marquée mais encore sur le plateau")
  helpers.assertEqual(j.src[idx(4, 3)], "e", "marque fraîche : créée par le coup du blanc")
  helpers.assertEqual(#j:pieces_a_retirer(), 0, "RIEN à retirer au 1er tour du noir")
  local _list_0 = j:coups()
  for _index_0 = 1, #_list_0 do
    local t = _list_0[_index_0]
    helpers.assertEqual(t.type, "tour", "le noir joue normalement : la marque fraîche n'impose rien")
  end
  local _list_1 = j:coups()
  for _index_0 = 1, #_list_1 do
    local t = _list_1[_index_0]
    if t.type == "tour" then
      helpers.assertFalse(arrivee(t)[1] == 4 and arrivee(t)[2] == 3, "on ne joue pas sur une pièce marquée : " .. tostring(cle_coup(t)))
    end
  end
  local c = trouver(j:coups(), {
    8,
    8
  }, {
    7,
    8
  })
  helpers.assertTrue(c ~= nil, "le joueur 2 a un coup : " .. tostring(liste_cles(j:coups())))
  j:jouer(c)
  helpers.assertEqual(j.b[idx(4, 3)], 4, "la marque survit au 1er tour du noir")
  helpers.assertEqual(#j:pieces_a_retirer(), 0, "toujours rien à retirer pour les blancs")
  local cb = trouver(j:coups(), {
    1,
    1
  }, {
    1,
    2
  })
  helpers.assertTrue(cb ~= nil, "les blancs ont un coup : " .. tostring(liste_cles(j:coups())))
  j:jouer(cb)
  helpers.assertEqual(j.trait, 2, "retour au noir : début de son 2e tour")
  helpers.assertEqual(j.b[idx(4, 3)], 0, "la case est vide DÈS le retour du trait, avant tout coup noir")
  helpers.assertEqual(j.src[idx(4, 3)], nil, "sa marque est effacée")
  helpers.assertTrue(j.retire, "le noir ne retire pas une deuxième pièce ce tour")
  helpers.assertEqual(#j:pieces_a_retirer(), 0, "plus rien à retirer")
  local _list_2 = j:coups()
  for _index_0 = 1, #_list_2 do
    local t = _list_2[_index_0]
    helpers.assertEqual(t.type, "tour", "le noir joue normalement : " .. tostring(liste_cles(j:coups())))
  end
  j:annuler()
  helpers.assertEqual(j.b[idx(4, 3)], 4, "marque restaurée par annuler")
  helpers.assertEqual(j.src[idx(4, 3)], "e", "son âge « e » d'avant le coup blanc est restauré")
  helpers.assertEqual(j.trait, 1, "trait restauré (Blanc au trait)")
  j:jouer(cb)
  local cn = trouver(j:coups(), {
    7,
    8
  }, {
    7,
    7
  })
  helpers.assertTrue(cn ~= nil, "le noir a un coup à son 2e tour : " .. tostring(liste_cles(j:coups())))
  j:jouer(cn)
  return helpers.assertEqual(j.b[idx(4, 3)], 0, "la case reste vide après le coup du noir")
end))
local compte
compte = function(j, code)
  local n = 0
  for i = 1, 64 do
    if j.b[i] == code then
      n = n + 1
    end
  end
  return n
end
local jouer_coup
jouer_coup = function(j, c)
  if c == nil then
    return false
  end
  j:jouer(c)
  return true
end
push(helpers.runTest("latrunculorum : captures simultanées, une seule pièce retirée par tour (Capturae Simultaneae)", function()
  local specs = {
    {
      4,
      5,
      1
    },
    {
      3,
      4,
      2
    },
    {
      2,
      4,
      1
    },
    {
      5,
      4,
      2
    },
    {
      6,
      4,
      1
    },
    {
      7,
      8,
      2
    },
    {
      8,
      8,
      2
    },
    {
      1,
      1,
      1
    },
    {
      1,
      2,
      1
    }
  }
  local j = construire(specs, 1)
  j:jouer(trouver(j:coups(), {
    4,
    5
  }, {
    4,
    4
  }))
  helpers.assertEqual(j.b[idx(3, 4)], 4, "le noir (3,4) est marqué")
  helpers.assertEqual(j.b[idx(5, 4)], 4, "le noir (5,4) est marqué au même coup")
  helpers.assertEqual(j.trait, 2, "trait du joueur 2")
  helpers.assertEqual(j.src[idx(3, 4)], "e", "marque fraîche (3,4)")
  helpers.assertEqual(j.src[idx(5, 4)], "e", "marque fraîche (5,4)")
  helpers.assertEqual(#j:pieces_a_retirer(), 0, "1er tour du noir : les deux marques sont fraîches, rien à retirer")
  local c1 = trouver(j:coups(), {
    8,
    8
  }, {
    8,
    7
  })
  helpers.assertTrue(c1 ~= nil, "le noir joue normalement : " .. tostring(liste_cles(j:coups())))
  j:jouer(c1)
  helpers.assertEqual(compte(j, 4), 2, "les deux marques survivent au 1er tour du noir")
  helpers.assertTrue(jouer_coup(j, trouver(j:coups(), {
    1,
    2
  }, {
    1,
    3
  })), "coup des Blancs")
  helpers.assertEqual(j.trait, 2, "début du 2e tour du joueur 2")
  helpers.assertEqual(#j:pieces_a_retirer(), 2, "deux pièces mûres à retirer")
  local retraits = { }
  local _list_0 = j:coups()
  for _index_0 = 1, #_list_0 do
    local c = _list_0[_index_0]
    helpers.assertEqual(c.type, "retrait", "seuls des retraits quand deux marques sont valides : " .. tostring(liste_cles(j:coups())))
    retraits[#retraits + 1] = c
  end
  helpers.assertEqual(#retraits, 2, "un coup de retrait par pièce marquée valide")
  j:jouer(retraits[1])
  helpers.assertEqual(compte(j, 4), 1, "UNE seule pièce retirée par le retrait")
  helpers.assertEqual(j.trait, 2, "le retrait ne change pas le trait")
  helpers.assertTrue(j.retire, "le drapeau `retire` est levé")
  local c = trouver(j:coups(), {
    7,
    8
  }, {
    7,
    7
  })
  helpers.assertTrue(c ~= nil, "après le retrait, les coups de jeu reviennent : " .. tostring(liste_cles(j:coups())))
  j:jouer(c)
  helpers.assertEqual(compte(j, 4), 1, "la seconde marque reste en place après le coup de jeu")
  helpers.assertEqual(j.trait, 1, "trait du joueur 1")
  helpers.assertFalse(j.retire, "le drapeau retombe au changement de trait")
  helpers.assertTrue(jouer_coup(j, trouver(j:coups(), {
    1,
    3
  }, {
    1,
    4
  })), "coup des Blancs")
  helpers.assertEqual(j.trait, 2, "début du 3e tour du joueur 2")
  helpers.assertEqual(#j:pieces_a_retirer(), 0, "plus rien à retirer au 3e tour")
  local _list_1 = j:coups()
  for _index_0 = 1, #_list_1 do
    local c = _list_1[_index_0]
    helpers.assertEqual(c.type, "tour", "des coups de jeu normaux")
  end
  helpers.assertTrue(jouer_coup(j, trouver(j:coups(), {
    7,
    7
  }, {
    7,
    6
  })), "coup des Noirs")
  helpers.assertEqual(compte(j, 4), 0, "la dernière marque a été retirée avant le coup des Noirs")
  local j2 = construire(specs, 1)
  j2:jouer(trouver(j2:coups(), {
    4,
    5
  }, {
    4,
    4
  }))
  j2:jouer(trouver(j2:coups(), {
    8,
    8
  }, {
    8,
    7
  }))
  j2:jouer(trouver(j2:coups(), {
    1,
    2
  }, {
    1,
    3
  }))
  j2:jouer(j2:coups()[1])
  helpers.assertEqual(compte(j2, 4), 1, "une marque retirée")
  j2:annuler()
  helpers.assertEqual(compte(j2, 4), 2, "annuler restaure la pièce retirée")
  helpers.assertEqual(j2.trait, 2, "trait restauré par annuler")
  return helpers.assertFalse(j2.retire, "le drapeau `retire` est restauré par annuler")
end))
push(helpers.runTest("latrunculorum : trois captures simultanées, une par tour sur trois tours (Capturae Simultaneae)", function()
  local j = construire({
    {
      4,
      5,
      1
    },
    {
      3,
      4,
      2
    },
    {
      2,
      4,
      1
    },
    {
      5,
      4,
      2
    },
    {
      6,
      4,
      1
    },
    {
      4,
      3,
      2
    },
    {
      4,
      2,
      1
    },
    {
      5,
      1,
      1
    },
    {
      6,
      1,
      1
    },
    {
      7,
      1,
      1
    },
    {
      7,
      8,
      2
    },
    {
      8,
      8,
      2
    },
    {
      1,
      8,
      2
    }
  }, 1)
  j:jouer(trouver(j:coups(), {
    4,
    5
  }, {
    4,
    4
  }))
  helpers.assertEqual(compte(j, 4), 3, "trois pièces marquées d'un coup")
  helpers.assertEqual(#j:pieces_a_retirer(), 0, "1er tour du noir : marques fraîches")
  local _list_0 = j:coups()
  for _index_0 = 1, #_list_0 do
    local c = _list_0[_index_0]
    helpers.assertEqual(c.type, "tour", "aucun retrait au 1er tour du noir")
  end
  helpers.assertTrue(jouer_coup(j, trouver(j:coups(), {
    8,
    8
  }, {
    8,
    7
  })), "coup de jeu du joueur 2")
  helpers.assertEqual(compte(j, 4), 3, "toujours trois marques après le 1er tour du noir")
  helpers.assertTrue(jouer_coup(j, trouver(j:coups(), {
    5,
    1
  }, {
    4,
    1
  })), "coup des Blancs")
  helpers.assertEqual(j.trait, 2, "début du 2e tour du joueur 2")
  local retraits = j:coups()
  helpers.assertEqual(#retraits, 3, "trois coups de retrait")
  for _index_0 = 1, #retraits do
    local c = retraits[_index_0]
    helpers.assertEqual(c.type, "retrait", "seuls des retraits")
  end
  j:jouer(retraits[2])
  helpers.assertEqual(compte(j, 4), 2, "une seule pièce retirée au tour 2")
  helpers.assertTrue(jouer_coup(j, trouver(j:coups(), {
    7,
    8
  }, {
    7,
    7
  })), "coup de jeu du joueur 2")
  helpers.assertEqual(compte(j, 4), 2, "toujours deux marques après le coup de jeu")
  helpers.assertTrue(jouer_coup(j, trouver(j:coups(), {
    6,
    1
  }, {
    5,
    1
  })), "coup des Blancs")
  helpers.assertEqual(j.trait, 2, "début du 3e tour du joueur 2")
  retraits = j:coups()
  helpers.assertEqual(#retraits, 2, "deux coups de retrait au tour 3")
  j:jouer(retraits[1])
  helpers.assertEqual(compte(j, 4), 1, "une seule pièce retirée au tour 3")
  helpers.assertTrue(jouer_coup(j, trouver(j:coups(), {
    7,
    7
  }, {
    7,
    6
  })), "coup de jeu du joueur 2")
  helpers.assertEqual(compte(j, 4), 1, "la dernière marque reste en place")
  helpers.assertTrue(jouer_coup(j, trouver(j:coups(), {
    7,
    1
  }, {
    6,
    1
  })), "coup des Blancs")
  helpers.assertEqual(j.trait, 2, "début du 4e tour du joueur 2")
  local _list_1 = j:coups()
  for _index_0 = 1, #_list_1 do
    local c = _list_1[_index_0]
    helpers.assertEqual(c.type, "tour", "une seule marque : plus de retrait obligatoire")
  end
  helpers.assertTrue(jouer_coup(j, trouver(j:coups(), {
    7,
    6
  }, {
    7,
    5
  })), "coup de jeu du joueur 2")
  helpers.assertEqual(compte(j, 4), 0, "la dernière marque retirée au quatrième tour")
  return helpers.assertEqual(#j:pieces_a_retirer(), 0, "plus rien à retirer")
end))
push(helpers.runTest("latrunculorum : trois marques mûres, un retrait par tour sur trois tours (Remotio)", function()
  local j = construire({
    {
      4,
      2,
      4
    },
    {
      4,
      4,
      4
    },
    {
      4,
      6,
      4
    },
    {
      3,
      2,
      1
    },
    {
      5,
      2,
      1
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
      3,
      6,
      1
    },
    {
      5,
      6,
      1
    },
    {
      1,
      4,
      1
    },
    {
      8,
      4,
      1
    },
    {
      1,
      1,
      2
    },
    {
      8,
      1,
      2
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
  }, 2)
  local _list_0 = {
    {
      4,
      2
    },
    {
      4,
      4
    },
    {
      4,
      6
    }
  }
  for _index_0 = 1, #_list_0 do
    local c = _list_0[_index_0]
    j.src[idx(c[1], c[2])] = "m"
  end
  j:recalculer_hachage()
  helpers.assertEqual(compte(j, 4), 3, "trois marques mûres")
  helpers.assertEqual(#j:marques_valides(), 3, "trois marques valides et encerclées")
  local retraits = j:coups()
  helpers.assertEqual(#retraits, 3, "trois coups de retrait : " .. tostring(liste_cles(retraits)))
  for _index_0 = 1, #retraits do
    local c = retraits[_index_0]
    helpers.assertEqual(c.type, "retrait", "seuls des retraits : " .. tostring(liste_cles(retraits)))
  end
  j:jouer(retraits[1])
  helpers.assertEqual(compte(j, 4), 2, "un seul retrait au 1er tour")
  helpers.assertEqual(j.trait, 2, "le retrait ne change pas le trait")
  helpers.assertTrue(j.retire, "drapeau `retire` levé")
  local c = trouver(j:coups(), {
    1,
    1
  }, {
    2,
    1
  })
  helpers.assertTrue(c ~= nil, "coup normal après le retrait : " .. tostring(liste_cles(j:coups())))
  j:jouer(c)
  helpers.assertEqual(j.trait, 1, "le coup normal passe le trait")
  helpers.assertEqual(compte(j, 4), 2, "les deux autres marques restent")
  j:jouer(trouver(j:coups(), {
    1,
    4
  }, {
    1,
    5
  }))
  helpers.assertEqual(j.trait, 2, "retour au Noir")
  helpers.assertEqual(compte(j, 4), 2, "deux marques au 2e tour")
  helpers.assertFalse(j.retire, "drapeau retombé au changement de trait")
  retraits = j:coups()
  helpers.assertEqual(#retraits, 2, "deux coups de retrait au 2e tour")
  j:jouer(retraits[1])
  helpers.assertEqual(compte(j, 4), 1, "un seul retrait au 2e tour")
  c = trouver(j:coups(), {
    8,
    1
  }, {
    7,
    1
  })
  helpers.assertTrue(c ~= nil, "coup normal après le 2e retrait : " .. tostring(liste_cles(j:coups())))
  j:jouer(c)
  helpers.assertEqual(j.trait, 1, "trait aux Blancs")
  j:jouer(trouver(j:coups(), {
    8,
    4
  }, {
    8,
    5
  }))
  helpers.assertEqual(j.trait, 2, "début du 3e tour du Noir")
  helpers.assertEqual(compte(j, 4), 0, "3e retrait automatique, toujours une seule pièce par tour")
  helpers.assertTrue(j.retire, "drapeau `retire` levé par le retrait automatique")
  local _list_1 = j:coups()
  for _index_0 = 1, #_list_1 do
    local c = _list_1[_index_0]
    helpers.assertEqual(c.type, "tour", "plus aucun retrait au 3e tour : " .. tostring(liste_cles(j:coups())))
  end
  c = trouver(j:coups(), {
    1,
    8
  }, {
    2,
    8
  })
  helpers.assertTrue(c ~= nil, "le Noir joue normalement au 3e tour")
  j:jouer(c)
  return helpers.assertEqual(compte(j, 4), 0, "plus aucune marque noire")
end))
push(helpers.runTest("latrunculorum : le drapeau `retire` survit à l'export/import", function()
  local j = construire({
    {
      4,
      5,
      1
    },
    {
      3,
      4,
      2
    },
    {
      2,
      4,
      1
    },
    {
      5,
      4,
      2
    },
    {
      6,
      4,
      1
    },
    {
      7,
      8,
      2
    },
    {
      8,
      8,
      2
    },
    {
      1,
      1,
      1
    },
    {
      1,
      2,
      1
    }
  }, 1)
  j:jouer(trouver(j:coups(), {
    4,
    5
  }, {
    4,
    4
  }))
  j:jouer(trouver(j:coups(), {
    8,
    8
  }, {
    8,
    7
  }))
  j:jouer(trouver(j:coups(), {
    1,
    2
  }, {
    1,
    3
  }))
  j:jouer(j:coups()[1])
  local texte_complet = j:exporter()
  local j2 = Latrunculorum.importer(texte_complet)
  helpers.assertTrue(j2.retire, "le drapeau est relu depuis la sauvegarde")
  helpers.assertEqual(compte(j2, 4), compte(j, 4), "mêmes pièces marquées")
  local ages
  ages = function(j)
    local t = { }
    for i, v in pairs(j.src) do
      t[i] = v
    end
    return concat((function()
      local _accum_0 = { }
      local _len_0 = 1
      for i, v in pairs(t) do
        _accum_0[_len_0] = tostring(i) .. ":" .. tostring(v)
        _len_0 = _len_0 + 1
      end
      return _accum_0
    end)(), ";")
  end
  helpers.assertEqual(ages(j2), ages(j), "les âges des marques sont conservés")
  helpers.assertEqual(ages(j), ages(j2), "et dans les deux sens")
  local src_relu = j2:exporter():match("\nsrc (%S+)")
  helpers.assertTrue(src_relu:find("m", 1, true) ~= nil, "la ligne src exportée contient bien le « m » (" .. tostring(src_relu) .. ")")
  helpers.assertEqual(liste_cles(j2:coups()), liste_cles(j:coups()), "mêmes coups légaux")
  local texte = texte_complet:gsub("\n?retire 1\n", "\n")
  local j3 = Latrunculorum.importer(texte)
  helpers.assertFalse(j3.retire, "une sauvegarde sans `retire` se lit comme faux")
  return helpers.assertTrue(texte_complet:match("\nretire 1\n") ~= nil, "la ligne `retire` est bien exportée")
end))
push(helpers.runTest("latrunculorum : annulation par contre-sandwich (Liberatio e Cinctura per Capturam Alterius)", function()
  local j = construire({
    {
      4,
      3,
      4
    },
    {
      4,
      2,
      1
    },
    {
      4,
      4,
      1
    },
    {
      3,
      1,
      2
    },
    {
      5,
      2,
      2
    },
    {
      1,
      1,
      1
    },
    {
      8,
      8,
      2
    },
    {
      8,
      1,
      2
    }
  }, 2)
  j.src[idx(4, 3)] = "e"
  local c = trouver(j:coups(), {
    3,
    1
  }, {
    3,
    2
  })
  helpers.assertTrue(c ~= nil, "le coup des Noirs (3,1)->(3,2) existe : " .. tostring(liste_cles(j:coups())))
  j:jouer(c)
  helpers.assertEqual(j.b[idx(4, 2)], 3, "le blanc (4,2) est marqué à son tour")
  helpers.assertEqual(j.b[idx(4, 3)], 2, "la capture du noir (4,3) est ANNULÉE (réactivée)")
  local a_retirer = j:pieces_a_retirer()
  helpers.assertEqual(#a_retirer, 0, "marque fraîche : rien à retirer encore")
  j:jouer(trouver(j:coups(), {
    1,
    1
  }, {
    1,
    2
  }))
  helpers.assertEqual(j.src[idx(4, 2)], "e", "la marque du blanc est encore fraîche (tour suivant des blancs)")
  helpers.assertEqual(#j:pieces_a_retirer(), 0, "toujours rien à retirer pour le blanc")
  j:jouer(trouver(j:coups(), {
    8,
    8
  }, {
    8,
    7
  }))
  helpers.assertEqual(j.trait, 1, "retour aux blancs")
  helpers.assertEqual(j.b[idx(4, 2)], 0, "la marque mûre du blanc a été retirée avant son coup")
  helpers.assertEqual(j.src[idx(4, 2)], nil, "sa marque est effacée")
  helpers.assertEqual(#j:pieces_a_retirer(), 0, "plus rien à retirer")
  j:annuler()
  helpers.assertEqual(j.b[idx(4, 2)], 3, "le blanc (4,2) est de nouveau marqué")
  j:annuler()
  j:annuler()
  helpers.assertEqual(j.b[idx(4, 2)], 1, "le blanc (4,2) est restauré actif")
  helpers.assertEqual(j.b[idx(4, 3)], 4, "la marque du noir (4,3) est restaurée")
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
push(helpers.runTest("latrunculorum : le décompte final compte les pièces marquées (Finis Ludi)", function()
  local j = construire({
    {
      8,
      8,
      2
    },
    {
      8,
      7,
      4
    },
    {
      7,
      8,
      4
    },
    {
      6,
      8,
      4
    },
    {
      1,
      1,
      1
    },
    {
      2,
      1,
      1
    }
  }, 2)
  local _list_0 = {
    {
      8,
      7
    },
    {
      7,
      8
    },
    {
      6,
      8
    }
  }
  for _index_0 = 1, #_list_0 do
    local c = _list_0[_index_0]
    j.src[idx(c[1], c[2])] = "m"
  end
  helpers.assertEqual(compte(j, 4), 3, "trois pièces noires marquées sur le plateau")
  helpers.assertEqual(j:fin(), Latrunculorum.MAT, "1 active + 3 marquées = 4 pièces noires contre 2 blanches : victoire noire")
  helpers.assertEqual(j:vainqueur(), 2, "vainqueur = Noirs")
  helpers.assertEqual(j:raison_fin(), "une seule piece", "la condition de fin reste basée sur les seules pièces actives")
  return helpers.assertTrue(j:evaluer() > 0, "l'évaluation donne la victoire aux Noirs (" .. tostring(j:evaluer()) .. ")")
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
      if c.type == "tour" and c.depart[1] == d[1] and c.depart[2] == d[2] and arrivee(c)[1] == a[1] and arrivee(c)[2] == a[2] then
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
local SAV_UTILISATEUR = [==[LATRUN 1
trait 1
phase 2
pp 20 20
demi 0
nul_apres 60
raison -
b 1 1 1 1 1 1 1 1 1 2 3 0 2 2 0 1 1 0 0 2 2 2 0 1 0 0 0 0 0 2 0 1 1 2 0 0 0 2 2 1 2 2 0 0 0 0 0 1 2 0 2 2 0 2 0 1 0 0 0 2 0 2 1 1
src ----------j-----------------------------------------------------
pile 42
s 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 1 1 0 0 0 0 0 ---------------------------------------------------------------- -
s 0 0 0 0 0 0 0 1 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 2 1 1 0 0 -366819356 799094364 ---------------------------------------------------------------- -
s 0 0 0 0 0 0 0 1 0 0 0 0 0 2 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 1 1 1 1 0 797638282 2035135282 ---------------------------------------------------------------- -
s 0 0 0 0 0 0 0 1 0 0 0 0 0 2 0 1 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 2 1 2 1 0 172423998 448414494 ---------------------------------------------------------------- -
s 0 0 0 0 0 0 0 1 0 0 0 0 0 2 0 1 0 0 2 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 1 1 2 2 0 -1171525974 279758226 ---------------------------------------------------------------- -
s 0 0 0 0 0 0 0 1 0 0 0 0 0 2 0 1 0 0 2 0 0 0 0 0 0 0 0 0 0 0 0 1 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 2 1 3 2 0 -57828418 -1224065634 ---------------------------------------------------------------- -
s 0 0 0 0 0 0 0 1 0 0 0 0 0 2 0 1 0 0 2 0 0 0 0 0 0 0 0 0 0 0 0 1 0 0 0 0 0 0 2 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 1 1 3 3 0 -2092755486 -1221035414 ---------------------------------------------------------------- -
s 0 0 0 0 0 0 0 1 0 0 0 0 0 2 0 1 0 0 2 0 0 0 0 1 0 0 0 0 0 0 0 1 0 0 0 0 0 0 2 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 2 1 4 3 0 2096659110 -1604060074 ---------------------------------------------------------------- -
s 0 0 0 0 0 0 0 1 0 0 0 0 0 2 0 1 0 0 2 0 0 0 0 1 0 0 0 0 0 0 0 1 0 0 0 0 0 0 2 0 0 0 0 0 0 0 0 0 0 0 2 0 0 0 0 0 0 0 0 0 0 0 0 0 1 1 4 4 0 320495346 -135783910 ---------------------------------------------------------------- -
s 0 0 0 0 0 0 1 1 0 0 0 0 0 2 0 1 0 0 2 0 0 0 0 1 0 0 0 0 0 0 0 1 0 0 0 0 0 0 2 0 0 0 0 0 0 0 0 0 0 0 2 0 0 0 0 0 0 0 0 0 0 0 0 0 2 1 5 4 0 1683374356 -1388545956 ---------------------------------------------------------------- -
s 0 0 0 0 0 0 1 1 0 0 0 0 0 2 0 1 0 0 2 0 0 0 0 1 0 0 0 0 0 2 0 1 0 0 0 0 0 0 2 0 0 0 0 0 0 0 0 0 0 0 2 0 0 0 0 0 0 0 0 0 0 0 0 0 1 1 5 5 0 -163495718 -1580727790 ---------------------------------------------------------------- -
s 0 0 0 0 0 1 1 1 0 0 0 0 0 2 0 1 0 0 2 0 0 0 0 1 0 0 0 0 0 2 0 1 0 0 0 0 0 0 2 0 0 0 0 0 0 0 0 0 0 0 2 0 0 0 0 0 0 0 0 0 0 0 0 0 2 1 6 5 0 -1768130518 -2138902366 ---------------------------------------------------------------- -
s 0 0 0 0 0 1 1 1 0 0 0 0 0 2 0 1 0 0 2 0 0 0 0 1 0 0 0 2 0 2 0 1 0 0 0 0 0 0 2 0 0 0 0 0 0 0 0 0 0 0 2 0 0 0 0 0 0 0 0 0 0 0 0 0 1 1 6 6 0 -438387312 223411360 ---------------------------------------------------------------- -
s 0 0 0 0 1 1 1 1 0 0 0 0 0 2 0 1 0 0 2 0 0 0 0 1 0 0 0 2 0 2 0 1 0 0 0 0 0 0 2 0 0 0 0 0 0 0 0 0 0 0 2 0 0 0 0 0 0 0 0 0 0 0 0 0 2 1 7 6 0 2101509826 -1944993510 ---------------------------------------------------------------- -
s 0 0 0 0 1 1 1 1 0 0 0 0 0 2 0 1 0 0 2 0 2 0 0 1 0 0 0 2 0 2 0 1 0 0 0 0 0 0 2 0 0 0 0 0 0 0 0 0 0 0 2 0 0 0 0 0 0 0 0 0 0 0 0 0 1 1 7 7 0 547539338 -243170062 ---------------------------------------------------------------- -
s 0 0 0 1 1 1 1 1 0 0 0 0 0 2 0 1 0 0 2 0 2 0 0 1 0 0 0 2 0 2 0 1 0 0 0 0 0 0 2 0 0 0 0 0 0 0 0 0 0 0 2 0 0 0 0 0 0 0 0 0 0 0 0 0 2 1 8 7 0 -868240842 -499363546 ---------------------------------------------------------------- -
s 0 0 0 1 1 1 1 1 0 0 0 0 0 2 0 1 0 0 2 0 2 2 0 1 0 0 0 2 0 2 0 1 0 0 0 0 0 0 2 0 0 0 0 0 0 0 0 0 0 0 2 0 0 0 0 0 0 0 0 0 0 0 0 0 1 1 8 8 0 1480414600 1433631960 ---------------------------------------------------------------- -
s 0 0 1 1 1 1 1 1 0 0 0 0 0 2 0 1 0 0 2 0 2 2 0 1 0 0 0 2 0 2 0 1 0 0 0 0 0 0 2 0 0 0 0 0 0 0 0 0 0 0 2 0 0 0 0 0 0 0 0 0 0 0 0 0 2 1 9 8 0 1933021174 -934546074 ---------------------------------------------------------------- -
s 0 0 1 1 1 1 1 1 0 0 0 0 0 2 0 1 0 0 2 0 2 2 0 1 0 0 0 2 0 2 0 1 0 0 0 0 0 0 2 0 0 0 0 0 0 0 0 0 0 0 2 0 0 2 0 0 0 0 0 0 0 0 0 0 1 1 9 9 0 1939179400 1274584 ---------------------------------------------------------------- -
s 0 1 1 1 1 1 1 1 0 0 0 0 0 2 0 1 0 0 2 0 2 2 0 1 0 0 0 2 0 2 0 1 0 0 0 0 0 0 2 0 0 0 0 0 0 0 0 0 0 0 2 0 0 2 0 0 0 0 0 0 0 0 0 0 2 1 10 9 0 982672256 1436782960 ---------------------------------------------------------------- -
s 0 1 1 1 1 1 1 1 0 0 0 0 0 2 0 1 0 0 2 0 2 2 0 1 0 0 0 2 0 2 0 1 0 0 0 0 0 0 2 0 0 0 0 0 0 0 0 0 0 0 2 0 0 2 0 0 0 0 0 0 0 2 0 0 1 1 10 10 0 1592860942 -1999946370 ---------------------------------------------------------------- -
s 0 1 1 1 1 1 1 1 0 0 0 0 0 2 0 1 0 0 2 0 2 2 0 1 0 0 0 2 0 2 0 1 0 0 0 0 0 0 2 0 0 0 0 0 0 0 0 1 0 0 2 0 0 2 0 0 0 0 0 0 0 2 0 0 2 1 11 10 0 -1352280710 97127058 ---------------------------------------------------------------- -
s 0 1 1 1 1 1 1 1 0 0 0 0 0 2 0 1 0 0 2 0 2 2 0 1 0 0 0 2 0 2 0 1 0 0 0 0 0 0 2 0 0 2 0 0 0 0 0 1 0 0 2 0 0 2 0 0 0 0 0 0 0 2 0 0 1 1 11 11 0 -1707199236 554673652 ---------------------------------------------------------------- -
s 0 1 1 1 1 1 1 1 0 0 0 0 0 2 0 1 0 0 2 0 2 2 0 1 0 0 0 2 0 2 0 1 0 0 0 0 0 0 2 1 0 2 0 0 0 0 0 1 0 0 2 0 0 2 0 0 0 0 0 0 0 2 0 0 2 1 12 11 0 -49409448 -6650904 ---------------------------------------------------------------- -
s 0 1 1 1 1 1 1 1 0 0 0 0 0 2 0 1 0 0 2 0 2 2 0 1 0 0 0 2 0 2 0 1 0 2 0 0 0 0 2 1 0 2 0 0 0 0 0 1 0 0 2 0 0 2 0 0 0 0 0 0 0 2 0 0 1 1 12 12 0 1111527214 1303700222 ---------------------------------------------------------------- -
s 0 1 1 1 1 1 1 1 0 0 0 0 0 2 0 1 0 0 2 0 2 2 0 1 0 0 0 2 0 2 0 1 0 2 0 0 0 0 2 1 0 2 0 0 0 0 0 1 0 0 2 0 0 2 0 1 0 0 0 0 0 2 0 0 2 1 13 12 0 -745479894 -1802176766 ---------------------------------------------------------------- -
s 0 1 1 1 1 1 1 1 0 0 0 0 0 2 0 1 0 0 2 0 2 2 0 1 0 0 0 2 0 2 0 1 0 2 0 0 0 0 2 1 0 2 0 0 0 0 0 1 2 0 2 0 0 2 0 1 0 0 0 0 0 2 0 0 1 1 13 13 0 -2074614518 -215946590 ---------------------------------------------------------------- -
s 0 1 1 1 1 1 1 1 0 0 0 0 0 2 0 1 0 0 2 0 2 2 0 1 0 0 0 2 0 2 0 1 0 2 0 0 0 0 2 1 0 2 0 0 0 0 0 1 2 0 2 0 0 2 0 1 0 0 0 0 0 2 0 1 2 1 14 13 0 -236034338 2071082350 ---------------------------------------------------------------- -
s 0 1 1 1 1 1 1 1 0 0 0 0 0 2 0 1 0 0 2 0 2 2 0 1 0 0 0 2 0 2 0 1 0 2 0 0 0 0 2 1 0 2 0 0 0 0 0 1 2 0 2 2 0 2 0 1 0 0 0 0 0 2 0 1 1 1 14 14 0 1354916340 1948871964 ---------------------------------------------------------------- -
s 1 1 1 1 1 1 1 1 0 0 0 0 0 2 0 1 0 0 2 0 2 2 0 1 0 0 0 2 0 2 0 1 0 2 0 0 0 0 2 1 0 2 0 0 0 0 0 1 2 0 2 2 0 2 0 1 0 0 0 0 0 2 0 1 2 1 15 14 0 -658962210 -9040018 ---------------------------------------------------------------- -
s 1 1 1 1 1 1 1 1 0 0 0 0 0 2 0 1 0 0 2 0 2 2 0 1 0 0 0 2 0 2 0 1 0 2 0 0 0 2 2 1 0 2 0 0 0 0 0 1 2 0 2 2 0 2 0 1 0 0 0 0 0 2 0 1 1 1 15 15 0 -1327619904 -2080934480 ---------------------------------------------------------------- -
s 1 1 1 1 1 1 1 1 1 0 0 0 0 2 0 1 0 0 2 0 2 2 0 1 0 0 0 2 0 2 0 1 0 2 0 0 0 2 2 1 0 2 0 0 0 0 0 1 2 0 2 2 0 2 0 1 0 0 0 0 0 2 0 1 2 1 16 15 0 -289559366 -1973207438 ---------------------------------------------------------------- -
s 1 1 1 1 1 1 1 1 1 0 0 0 0 2 0 1 0 0 2 0 2 2 0 1 0 0 0 2 0 2 0 1 0 2 0 0 0 2 2 1 0 2 0 0 0 0 0 1 2 0 2 2 0 2 0 1 0 0 0 2 0 2 0 1 1 1 16 16 0 1411954368 241147824 ---------------------------------------------------------------- -
s 1 1 1 1 1 1 1 1 1 0 0 0 0 2 0 1 1 0 2 0 2 2 0 1 0 0 0 2 0 2 0 1 0 2 0 0 0 2 2 1 0 2 0 0 0 0 0 1 2 0 2 2 0 2 0 1 0 0 0 2 0 2 0 1 2 1 17 16 0 962092362 1137123042 ---------------------------------------------------------------- -
s 1 1 1 1 1 1 1 1 1 0 0 0 0 2 0 1 1 0 2 0 2 2 0 1 0 2 0 2 0 2 0 1 0 2 0 0 0 2 2 1 0 2 0 0 0 0 0 1 2 0 2 2 0 2 0 1 0 0 0 2 0 2 0 1 1 1 17 17 0 1745619052 1059090532 ---------------------------------------------------------------- -
s 1 1 1 1 1 1 1 1 1 0 0 0 0 2 0 1 1 0 2 0 2 2 0 1 1 2 0 2 0 2 0 1 0 2 0 0 0 2 2 1 0 2 0 0 0 0 0 1 2 0 2 2 0 2 0 1 0 0 0 2 0 2 0 1 2 1 18 17 0 201760438 248066758 ---------------------------------------------------------------- -
s 1 1 1 1 1 1 1 1 1 0 0 0 0 2 0 1 1 0 2 2 2 2 0 1 1 2 0 2 0 2 0 1 0 2 0 0 0 2 2 1 0 2 0 0 0 0 0 1 2 0 2 2 0 2 0 1 0 0 0 2 0 2 0 1 1 1 18 18 0 -2094748452 200259700 ---------------------------------------------------------------- -
s 1 1 1 1 1 1 1 1 1 0 0 0 0 2 0 1 1 0 2 2 2 2 0 1 1 2 0 2 0 2 0 1 1 2 0 0 0 2 2 1 0 2 0 0 0 0 0 1 2 0 2 2 0 2 0 1 0 0 0 2 0 2 0 1 2 1 19 18 0 -717500106 -1224161210 ---------------------------------------------------------------- -
s 1 1 1 1 1 1 1 1 1 0 0 0 0 2 0 1 1 0 2 2 2 2 0 1 1 2 0 2 0 2 0 1 1 2 0 0 0 2 2 1 2 2 0 0 0 0 0 1 2 0 2 2 0 2 0 1 0 0 0 2 0 2 0 1 1 1 19 19 0 1013521574 2146307734 ---------------------------------------------------------------- -
s 1 1 1 1 1 1 1 1 1 0 0 0 0 2 0 1 1 0 2 2 2 2 0 1 1 2 0 2 0 2 0 1 1 2 0 0 0 2 2 1 2 2 0 0 0 0 0 1 2 0 2 2 0 2 0 1 0 0 0 2 0 2 1 1 2 1 20 19 0 -1743173136 386859488 ---------------------------------------------------------------- -
s 1 1 1 1 1 1 1 1 1 0 0 0 2 2 0 1 1 0 2 2 2 2 0 1 1 2 0 2 0 2 0 1 1 2 0 0 0 2 2 1 2 2 0 0 0 0 0 1 2 0 2 2 0 2 0 1 0 0 0 2 0 2 1 1 1 2 20 20 0 -1155105976 836772088 ---------------------------------------------------------------- -
s 1 1 1 1 1 1 1 1 1 0 1 0 2 2 0 1 1 0 4 2 2 2 0 1 0 4 0 2 0 2 0 1 1 2 0 0 0 2 2 1 2 2 0 0 0 0 0 1 2 0 2 2 0 2 0 1 0 0 0 2 0 2 1 1 2 2 20 20 0 -322199521 793565970 ------------------j------j-------------------------------------- -]==]
push(helpers.runTest("latrunculorum : rechargement de la partie réelle de l'utilisateur", function()
  local j = Latrunculorum.importer(SAV_UTILISATEUR)
  helpers.assertEqual(j.phase, 2, "partie en phase 2")
  helpers.assertEqual(j.trait, 1, "les Blancs au trait")
  helpers.assertEqual(j.b[idx(8, 4)], 1, "pièce blanche en (8,4)")
  helpers.assertEqual(j.b[idx(7, 4)], 0, "case (7,4) libre")
  local c = trouver(j:coups(), {
    8,
    4
  }, {
    7,
    4
  })
  helpers.assertTrue(c ~= nil, "le coup (8,4)->(7,4) doit être légal")
  local avant = concat(j.b, ",")
  j:jouer(c)
  helpers.assertEqual(j.b[idx(7, 4)], 1, "la pièce blanche avance en (7,4)")
  j:annuler()
  return helpers.assertEqual(concat(j.b, ","), avant, "annulation de ce coup")
end))
local SAV_NOIRS
SAV_NOIRS = function()
  local j = Latrunculorum.importer(SAV_UTILISATEUR)
  local c = trouver(j:coups(), {
    8,
    4
  }, {
    7,
    4
  })
  j:jouer(c)
  return j
end
push(helpers.runTest("latrunculorum : la machine trouve un coup au niveau 1 (position réelle)", function()
  local j = SAV_NOIRS()
  helpers.assertEqual(j.trait, 2, "après le coup blanc, les Noirs au trait")
  local r = Recherche.nouveau(j, {
    niveau = 1
  })
  while not r.fini do
    r:avancer(50)
  end
  helpers.assertTrue(r.meilleur ~= nil, "la recherche rend un coup")
  return helpers.assertTrue(r.noeuds < 5000, "recherche terminée en moins de 5000 nœuds (mesuré " .. tostring(r.noeuds) .. ")")
end))
push(helpers.runTest("latrunculorum : Adversaire rend un coup au niveau 1 (position réelle)", function()
  local j = SAV_NOIRS()
  local adv = Adversaire.nouveau({
    niveau = 1,
    uim = FauxUIManager.new()
  })
  local coup = nil
  local appels = 0
  adv:reflechir(j, function(c)
    appels = appels + 1
    coup = c
  end)
  adv.uim:avancer()
  helpers.assertEqual(appels, 1, "rappel appelé une seule fois")
  helpers.assertTrue(coup ~= nil, "l'Adversaire rend un coup non nil")
  local rendered = cle_coup(coup)
  local legal = false
  local _list_0 = j:coups()
  for _index_0 = 1, #_list_0 do
    local c = _list_0[_index_0]
    if cle_coup(c) == rendered then
      legal = true
    end
  end
  return helpers.assertTrue(legal, "le coup rendu « " .. tostring(rendered) .. " » est légal")
end))
push(helpers.runTest("latrunculorum : la marque héritée « j » en (3,2) est retirée", function()
  local j = Latrunculorum.importer(SAV_UTILISATEUR)
  helpers.assertEqual(j.b[idx(3, 2)], 3, "pièce blanche marquée en (3,2)")
  helpers.assertEqual(j.src[idx(3, 2)], "j", "marque héritée « j »")
  helpers.assertEqual(#j:marques_valides(), 1, "la marque « j » est valide")
  local a_retirer = j:pieces_a_retirer()[1]
  helpers.assertEqual(tostring(a_retirer[1]) .. "," .. tostring(a_retirer[2]), "3,2", "à retirer en (3,2)")
  local c = trouver(j:coups(), {
    8,
    4
  }, {
    7,
    4
  })
  j:jouer(c)
  helpers.assertEqual(j.trait, 2, "aux Noirs")
  helpers.assertEqual(j.b[idx(3, 2)], 3, "la marque « j » reste pendant le tour du Noir")
  local cn = j:coups()[1]
  helpers.assertEqual(cn.type, "tour", "le Noir joue normalement")
  j:jouer(cn)
  helpers.assertEqual(j.trait, 1, "retour aux Blancs")
  helpers.assertEqual(j.b[idx(3, 2)], 0, "la pièce (3,2) est retirée avant le coup des Blancs")
  return helpers.assertEqual(j.src[idx(3, 2)], nil, "sa marque est effacée")
end))
push(helpers.runTest("latrunculorum : le hachage distingue marque fraîche et marque mûre", function()
  local Fraiche = construire({
    {
      4,
      1,
      1
    },
    {
      4,
      3,
      2
    },
    {
      4,
      4,
      1
    },
    {
      1,
      1,
      1
    },
    {
      8,
      8,
      2
    }
  }, 1)
  Fraiche:jouer(trouver(Fraiche:coups(), {
    4,
    1
  }, {
    4,
    2
  }))
  local Mure = construire({
    {
      4,
      2,
      1
    },
    {
      4,
      3,
      4
    },
    {
      4,
      4,
      1
    },
    {
      1,
      1,
      1
    },
    {
      8,
      8,
      2
    }
  }, 2)
  Mure.src[idx(4, 3)] = "m"
  helpers.assertEqual(concat(Fraiche.b, ","), concat(Mure.b, ","), "même plateau")
  helpers.assertEqual(Fraiche.trait, Mure.trait, "même trait")
  helpers.assertEqual("#" .. tostring(Fraiche.h1) .. "," .. tostring(Fraiche.h2), "#" .. tostring(Mure.h1) .. "," .. tostring(Mure.h2), "hachages DIFFÉRENTS malgré le même plateau")
  local h
  h = function(j)
    return tostring(j.h1) .. "," .. tostring(j.h2)
  end
  helpers.assertEqual(h(Mure), h(Mure), "hachage stable")
  local Mure2 = construire({
    {
      4,
      1,
      1
    },
    {
      4,
      3,
      4
    },
    {
      4,
      4,
      1
    },
    {
      1,
      1,
      3
    },
    {
      8,
      8,
      2
    }
  }, 2)
  Mure2.src[idx(4, 3)] = "m"
  Mure2.src[idx(1, 1)] = "m"
  return helpers.assertTrue(h(Mure) ~= h(Mure2), "une marque mûre de plus change le hachage")
end))
push(helpers.runTest("latrunculorum : aller-retour jouer/annuler sur 100 parties aléatoires", function()
  math.randomseed(20261010)
  local etat
  etat = function(j)
    local ages = { }
    for i, v in pairs(j.src) do
      ages[#ages + 1] = tostring(i) .. ":" .. tostring(v)
    end
    table.sort(ages)
    return tostring(concat(j.b, ",")) .. "|" .. tostring(j.trait) .. "|" .. tostring(j.phase) .. "|" .. tostring(j.h1) .. "|" .. tostring(j.h2) .. "|" .. tostring(concat(ages, ";"))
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
  while n < 80 do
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
  end
  return "limite", n
end
local score
score = function(w, gagne)
  if w == "nul" or w == "limite" then
    return 0
  end
  if w == 0 or w == nil then
    return 0.5
  end
  return (w == gagne) and 1 or 0
end
push(helpers.runTest("latrunculorum : niveau 2 contre joueur aléatoire, 2 parties complètes", function()
  math.randomseed(20261010)
  local scores = 0
  for g = 1, 2 do
    local fort = (g % 2 == 1) and 1 or 2
    local lb = fort == 1 and 2 or 0
    local ln = fort == 1 and 0 or 2
    local w, n = jouer_partie(lb, ln)
    helpers.assertTrue(n <= 80, "partie de " .. tostring(n) .. " demi-coups")
    scores = scores + score(w, fort)
  end
  return helpers.assertTrue(scores >= 0.5, "le niveau 2 ne doit pas être écrasé, score " .. tostring(scores))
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
    local ages
    ages = function(x)
      local l = { }
      for i, v in pairs(x.src) do
        l[#l + 1] = tostring(i) .. ":" .. tostring(v)
      end
      table.sort(l)
      return concat(l, ";")
    end
    helpers.assertEqual(ages(j2), ages(j), "memes ages de marques (partie " .. tostring(partie) .. ")")
    if #j.pile > 0 then
      j:annuler()
      j2:annuler()
      helpers.assertEqual(tostring(j.h1) .. "," .. tostring(j.h2), tostring(j2.h1) .. "," .. tostring(j2.h2), "annuler (partie " .. tostring(partie) .. ")")
      helpers.assertEqual(liste_cles(j2:coups()), liste_cles(j:coups()), "coups apres annuler (partie " .. tostring(partie) .. ")")
    end
  end
end))
local POS_RETRAIT = {
  {
    5,
    4,
    1
  },
  {
    7,
    5,
    1
  },
  {
    6,
    5,
    2
  },
  {
    6,
    6,
    2
  },
  {
    8,
    8,
    2
  },
  {
    1,
    1,
    2
  },
  {
    1,
    8,
    1
  },
  {
    8,
    1,
    1
  }
}
local etat_complet
etat_complet = function(j)
  local ages = { }
  for i, v in pairs(j.src) do
    ages[#ages + 1] = tostring(i) .. ":" .. tostring(v)
  end
  table.sort(ages)
  return tostring(concat(j.b, ",")) .. "|" .. tostring(j.trait) .. "|" .. tostring(j.phase) .. "|" .. tostring(j.demi_sans_capture) .. "|" .. tostring(j.retire and 1 or 0) .. "|" .. tostring(j.h1) .. "," .. tostring(j.h2) .. "|" .. tostring(concat(ages, ";"))
end
push(helpers.runTest("latrunculorum : retrait automatique dès le retour du trait, avant le coup du propriétaire", function()
  local j = construire(POS_RETRAIT, 1)
  local c = trouver(j:coups(), {
    5,
    4
  }, {
    5,
    5
  })
  helpers.assertTrue(c ~= nil, "e4->e5 est légal : " .. tostring(liste_cles(j:coups())))
  j:jouer(c)
  helpers.assertEqual(j.trait, 2, "aux Noirs")
  helpers.assertEqual(j.b[idx(6, 5)], 4, "le noir f5 (6,5) est marqué")
  helpers.assertEqual(j.src[idx(6, 5)], "e", "marque fraîche")
  helpers.assertEqual(j.demi_sans_capture, 0, "le sandwich remet le compteur à zéro")
  local cn = trouver(j:coups(), {
    8,
    8
  }, {
    8,
    7
  })
  helpers.assertTrue(cn ~= nil, "le Noir a un coup à son 1er tour")
  j:jouer(cn)
  helpers.assertEqual(j.b[idx(6, 5)], 4, "la marque fraîche survit au 1er tour du Noir")
  helpers.assertEqual(j.demi_sans_capture, 1, "un demi-coup sans capture")
  local avant = etat_complet(j)
  local cb = trouver(j:coups(), {
    1,
    8
  }, {
    1,
    7
  })
  helpers.assertTrue(cb ~= nil, "le Blanc a un coup : " .. tostring(liste_cles(j:coups())))
  j:jouer(cb)
  helpers.assertEqual(j.trait, 2, "le trait est de nouveau aux Noirs")
  helpers.assertEqual(j.b[idx(6, 5)], 0, "la case est VIDE dès le retour du trait, avant tout coup noir")
  helpers.assertEqual(j.src[idx(6, 5)], nil, "la marque est effacée")
  helpers.assertTrue(j.retire, "le Noir ne peut pas retirer une 2e pièce ce tour")
  helpers.assertEqual(j.demi_sans_capture, 0, "le retrait automatique compte comme une capture")
  helpers.assertEqual(#j:pieces_a_retirer(), 0, "rien de plus à retirer")
  local final = construire({
    {
      5,
      5,
      1
    },
    {
      7,
      5,
      1
    },
    {
      1,
      7,
      1
    },
    {
      8,
      1,
      1
    },
    {
      6,
      6,
      2
    },
    {
      8,
      7,
      2
    },
    {
      1,
      1,
      2
    }
  }, 2)
  helpers.assertEqual(tostring(j.h1) .. "," .. tostring(j.h2), tostring(final.h1) .. "," .. tostring(final.h2), "le hachage est recalculé après le retrait")
  helpers.assertEqual(j:fin(), nil, "la partie continue après le retrait")
  j:annuler()
  return helpers.assertEqual(etat_complet(j), avant, "annuler! restaure b, src, retire, demi_sans_capture, trait et hachage")
end))
local POS_DOUBLE = {
  {
    5,
    4,
    1
  },
  {
    7,
    5,
    1
  },
  {
    3,
    5,
    1
  },
  {
    6,
    5,
    2
  },
  {
    4,
    5,
    2
  },
  {
    6,
    6,
    2
  },
  {
    8,
    8,
    2
  },
  {
    1,
    1,
    2
  },
  {
    1,
    8,
    1
  },
  {
    8,
    1,
    1
  }
}
push(helpers.runTest("latrunculorum : deux marques mûres gardent les coups retrait et le trait", function()
  local j = construire(POS_DOUBLE, 1)
  j:jouer(trouver(j:coups(), {
    5,
    4
  }, {
    5,
    5
  }))
  helpers.assertEqual(compte(j, 4), 2, "deux noirs marqués d'un coup")
  helpers.assertEqual(j.src[idx(4, 5)], "e", "marque fraîche (4,5)")
  helpers.assertEqual(j.src[idx(6, 5)], "e", "marque fraîche (6,5)")
  j:jouer(trouver(j:coups(), {
    8,
    8
  }, {
    8,
    7
  }))
  helpers.assertEqual(compte(j, 4), 2, "les deux marques survivent au 1er tour du Noir")
  j:jouer(trouver(j:coups(), {
    1,
    8
  }, {
    1,
    7
  }))
  helpers.assertEqual(j.trait, 2, "retour au Noir")
  helpers.assertEqual(compte(j, 4), 2, "DEUX marques : aucun retrait automatique")
  local retraits = j:coups()
  helpers.assertEqual(#retraits, 2, "un coup retrait par marque")
  for _index_0 = 1, #retraits do
    local c = retraits[_index_0]
    helpers.assertEqual(c.type, "retrait", "seuls des retraits : " .. tostring(liste_cles(retraits)))
  end
  j:jouer(retraits[1])
  helpers.assertEqual(compte(j, 4), 1, "une seule pièce retirée")
  helpers.assertEqual(j.trait, 2, "le retrait ne change PAS le trait")
  helpers.assertTrue(j.retire, "drapeau retire levé")
  j:jouer(trouver(j:coups(), {
    8,
    7
  }, {
    8,
    6
  }))
  helpers.assertEqual(compte(j, 4), 1, "la 2e marque reste jusqu'au tour suivant")
  helpers.assertEqual(j.trait, 1, "trait aux Blancs")
  helpers.assertFalse(j.retire, "retire retombe au changement de trait")
  j:jouer(trouver(j:coups(), {
    1,
    7
  }, {
    1,
    6
  }))
  helpers.assertEqual(j.trait, 2, "retour au Noir")
  helpers.assertEqual(compte(j, 4), 0, "la dernière marque est enlevée avant le coup du Noir")
  return helpers.assertTrue(j.retire, "drapeau retire levé pour ce tour")
end))
push(helpers.runTest("latrunculorum : valeur — le sandwich d'abord, le saut sans bonus", function()
  local j = construire({
    {
      5,
      4,
      1
    },
    {
      7,
      5,
      1
    },
    {
      6,
      5,
      2
    },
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
      8,
      8,
      2
    },
    {
      1,
      8,
      2
    }
  }, 1)
  local sandwich = trouver(j:coups(), {
    5,
    4
  }, {
    5,
    5
  })
  local saut = trouver(j:coups(), {
    1,
    1
  }, {
    3,
    1
  })
  helpers.assertTrue(sandwich ~= nil, "le coup sandwich existe : " .. tostring(liste_cles(j:coups())))
  helpers.assertTrue(saut ~= nil, "le saut existe : " .. tostring(liste_cles(j:coups())))
  local plateau = concat(j.b, ",")
  local vs = j:valeur(sandwich)
  local vj = j:valeur(saut)
  helpers.assertEqual(concat(j.b, ","), plateau, "valeur restitue le plateau exactement")
  helpers.assertTrue(vs > vj, "le sandwich (" .. tostring(vs) .. ") passe avant le saut (" .. tostring(vj) .. ")")
  return helpers.assertTrue(vj < 100, "le saut n'a pas le bonus de capture 100 : " .. tostring(vj))
end))
local abs, floor
do
  local _obj_0 = math
  abs, floor = _obj_0.abs, _obj_0.floor
end
local XI, YI = { }, { }
for i = 1, 64 do
  XI[i] = ((i - 1) % 8) + 1
  YI[i] = floor((i - 1) / 8) + 1
end
local DIRS_REF = {
  {
    1,
    0
  },
  {
    -1,
    0
  },
  {
    0,
    1
  },
  {
    0,
    -1
  }
}
local dans_ref
dans_ref = function(x, y)
  return x >= 1 and x <= 8 and y >= 1 and y <= 8
end
local encercle_ref
encercle_ref = function(w, pos, cap)
  local x, y = XI[pos], YI[pos]
  if x > 1 and x < 8 and w[idx(x - 1, y)] == cap and w[idx(x + 1, y)] == cap then
    return true
  end
  if y > 1 and y < 8 and w[idx(x, y - 1)] == cap and w[idx(x, y + 1)] == cap then
    return true
  end
  if x == 1 and y == 1 then
    return w[idx(2, 1)] == cap and w[idx(1, 2)] == cap
  end
  if x == 8 and y == 1 then
    return w[idx(8, 2)] == cap and w[idx(7, 1)] == cap
  end
  if x == 1 and y == 8 then
    return w[idx(1, 7)] == cap and w[idx(2, 8)] == cap
  end
  if x == 8 and y == 8 then
    return w[idx(8, 7)] == cap and w[idx(7, 8)] == cap
  end
  return false
end
local simples_ref
simples_ref = function(w, i, t)
  local x, y = XI[i], YI[i]
  local res = { }
  for _index_0 = 1, #DIRS_REF do
    local d = DIRS_REF[_index_0]
    local nx, ny = x + d[1], y + d[2]
    if dans_ref(nx, ny) and w[idx(nx, ny)] == 0 then
      res[#res + 1] = idx(nx, ny)
    end
  end
  return res
end
local sauts_ref
sauts_ref = function(w, i, t)
  local x, y = XI[i], YI[i]
  local res = { }
  for _index_0 = 1, #DIRS_REF do
    local d = DIRS_REF[_index_0]
    local nx, ny = x + d[1], y + d[2]
    if dans_ref(nx, ny) and w[idx(nx, ny)] == t then
      local lx, ly = nx + d[1], ny + d[2]
      if dans_ref(lx, ly) and w[idx(lx, ly)] == 0 then
        res[#res + 1] = {
          dest = idx(lx, ly),
          saute = idx(nx, ny)
        }
      end
    end
  end
  return res
end
local marques_ref
marques_ref = function(j)
  local code = j.trait + 2
  local opp = 3 - j.trait
  local res = { }
  for i = 1, 64 do
    local _continue_0 = false
    repeat
      if not (j.b[i] == code) then
        _continue_0 = true
        break
      end
      local s = j.src[i]
      if s == "e" then
        _continue_0 = true
        break
      end
      if s == "j" or encercle_ref(j.b, i, opp) then
        res[#res + 1] = i
      end
      _continue_0 = true
    until true
    if not _continue_0 then
      break
    end
  end
  return res
end
local coups_ref
coups_ref = function(j)
  local out = { }
  if j.phase == 1 then
    for y = 1, 8 do
      for x = 1, 8 do
        if j.b[idx(x, y)] == 0 then
          out[#out + 1] = cle_coup({
            type = "placement",
            x = x,
            y = y
          })
        end
      end
    end
    return out
  end
  local marques = marques_ref(j)
  if #marques >= 2 and not j.retire then
    for _index_0 = 1, #marques do
      local i = marques[_index_0]
      out[#out + 1] = cle_coup({
        type = "retrait",
        x = XI[i],
        y = YI[i]
      })
    end
    return out
  end
  for i = 1, 64 do
    local _continue_0 = false
    repeat
      if not (j.b[i] == j.trait) then
        _continue_0 = true
        break
      end
      local depart = {
        XI[i],
        YI[i]
      }
      local _list_0 = simples_ref(j.b, i, j.trait)
      for _index_0 = 1, #_list_0 do
        local d = _list_0[_index_0]
        out[#out + 1] = cle_coup({
          type = "tour",
          depart = {
            depart[1],
            depart[2]
          },
          chemin = {
            {
              XI[d],
              YI[d]
            }
          }
        })
      end
      local _list_1 = sauts_ref(j.b, i, j.trait)
      for _index_0 = 1, #_list_1 do
        local h = _list_1[_index_0]
        out[#out + 1] = cle_coup({
          type = "tour",
          depart = {
            depart[1],
            depart[2]
          },
          chemin = {
            {
              XI[h.dest],
              YI[h.dest]
            }
          },
          saute = {
            XI[h.saute],
            YI[h.saute]
          }
        })
      end
      _continue_0 = true
    until true
    if not _continue_0 then
      break
    end
  end
  return out
end
local fin_ref
fin_ref = function(j)
  if j.phase ~= 2 then
    return nil, nil
  end
  local t, opp = j.trait, 3 - j.trait
  local nt, no = 0, 0
  local ct, co = 0, 0
  for i = 1, 64 do
    local v = j.b[i]
    if v == t then
      nt = nt + 1
      ct = ct + 1
    elseif v == opp then
      no = no + 1
      co = co + 1
    elseif v == t + 2 then
      ct = ct + 1
    elseif v == opp + 2 then
      co = co + 1
    end
  end
  local resultat = (ct > co and Latrunculorum.MAT) or (ct < co and -Latrunculorum.MAT) or 0
  if nt <= 1 or no <= 1 then
    return resultat, "une seule piece"
  end
  if #(coups_ref(j)) == 0 then
    return resultat, "aucun coup"
  end
  if j.demi_sans_capture >= j.nul_apres then
    return 0, "nul"
  end
  return nil, nil
end
local bonus_ref
bonus_ref = function(i)
  return floor(7 - (abs(XI[i] - 4.5) + abs(YI[i] - 4.5)))
end
local mobilite_ref
mobilite_ref = function(j, couleur)
  local n = 0
  for i = 1, 64 do
    local _continue_0 = false
    repeat
      if not (j.b[i] == couleur) then
        _continue_0 = true
        break
      end
      n = n + #(simples_ref(j.b, i, couleur))
      n = n + #(sauts_ref(j.b, i, couleur))
      _continue_0 = true
    until true
    if not _continue_0 then
      break
    end
  end
  return n
end
local evaluer_ref
evaluer_ref = function(j)
  local t, opp = j.trait, 3 - j.trait
  if j.phase == 1 then
    local s = 0
    for i = 1, 64 do
      local v = j.b[i]
      if v == t then
        s = s + (10 + bonus_ref(i))
      elseif v == opp then
        s = s - (10 + bonus_ref(i))
      end
    end
    return s
  end
  local s = 0
  for i = 1, 64 do
    local v = j.b[i]
    if v == t then
      s = s + 100
    elseif v == opp then
      s = s - 100
    elseif v == t + 2 then
      s = s + (encercle_ref(j.b, i, opp) and 130 or 100)
    elseif v == opp + 2 then
      s = s - (encercle_ref(j.b, i, t) and 130 or 100)
    end
  end
  return s + 3 * (mobilite_ref(j, t) - mobilite_ref(j, opp))
end
local etat_reference
etat_reference = function(j)
  local ages = { }
  for i, v in pairs(j.src) do
    ages[#ages + 1] = tostring(i) .. ":" .. tostring(v)
  end
  table.sort(ages)
  local h1, h2 = j:hachage()
  return tostring(concat(j.b, ",")) .. "|" .. tostring(j.trait) .. "|" .. tostring(j.phase) .. "|" .. tostring(j.pp[1]) .. "," .. tostring(j.pp[2]) .. "|" .. tostring(j.demi_sans_capture) .. "|" .. tostring(j.retire and 1 or 0) .. "|" .. tostring(j.nul_apres) .. "|" .. tostring(j.raison or '-') .. "|" .. tostring(h1) .. "," .. tostring(h2) .. "|" .. tostring(concat(ages, ";"))
end
local copier_position
copier_position = function(src)
  local j = Latrunculorum.nouveau({
    nul_apres = src.nul_apres
  })
  do
    local _accum_0 = { }
    local _len_0 = 1
    local _list_0 = src.b
    for _index_0 = 1, #_list_0 do
      local v = _list_0[_index_0]
      _accum_0[_len_0] = v
      _len_0 = _len_0 + 1
    end
    j.b = _accum_0
  end
  for i, v in pairs(src.src) do
    j.src[i] = v
  end
  j.trait, j.phase = src.trait, src.phase
  j.pp = {
    src.pp[1],
    src.pp[2]
  }
  j.demi_sans_capture = src.demi_sans_capture
  j.retire = src.retire
  j:recalculer_hachage()
  return j
end
push(helpers.runTest("latrunculorum : equivalence coups/fin/hachage/evaluation et jouer-annuler (300 positions)", function()
  math.randomseed(20261124)
  local positions = { }
  while #positions < 300 do
    local j = Latrunculorum.nouveau()
    for ply = 1, 70 do
      if j:fin() ~= nil then
        break
      end
      local coups = j:coups()
      if #coups == 0 then
        break
      end
      if ply % 2 == 0 then
        positions[#positions + 1] = copier_position(j)
        if #positions >= 300 then
          break
        end
      end
      j:jouer(coups[math.random(#coups)])
    end
  end
  helpers.assertEqual(#positions, 300, "300 positions generees")
  local verifier_hachage
  verifier_hachage = function(j, ou)
    local h1, h2 = j:hachage()
    local c1, c2 = j:hachage_complet()
    return helpers.assertEqual(tostring(h1) .. "," .. tostring(h2), tostring(c1) .. "," .. tostring(c2), "hachage incremental == complet (" .. tostring(ou) .. ")")
  end
  local verifier_retour
  verifier_retour = function(j, prof, ou)
    local avant = etat_reference(j)
    verifier_hachage(j, ou)
    if prof == 0 then
      return true
    end
    local coups = j:coups()
    if #coups == 0 then
      return true
    end
    local c = coups[math.random(#coups)]
    j:jouer(c)
    verifier_retour(j, prof - 1, tostring(ou) .. ">" .. tostring(cle_coup(c)))
    j:annuler()
    helpers.assertEqual(etat_reference(j), avant, "etat restaure par annuler (" .. tostring(ou) .. ">" .. tostring(cle_coup(c)) .. ")")
    return verifier_hachage(j, tostring(ou) .. "~" .. tostring(cle_coup(c)))
  end
  for n = 1, 300 do
    local j = positions[n]
    helpers.assertEqual(liste_cles(j:coups()), concat(coups_ref(j), " ; "), "memes coups legaux (position " .. tostring(n) .. ")")
    local f, raison = fin_ref(j)
    helpers.assertEqual(j:fin(), f, "meme fin! (position " .. tostring(n) .. ")")
    helpers.assertEqual(j.raison or "-", raison or "-", "meme raison de fin (position " .. tostring(n) .. ")")
    verifier_hachage(j, "position " .. tostring(n))
    helpers.assertEqual(j:evaluer(), evaluer_ref(j), "meme evaluation (position " .. tostring(n) .. ")")
    verifier_retour(j, 3, "position " .. tostring(n))
  end
  return true
end))
if not helpers.report(results) then
  os.exit(1)
end
return print("All tests passed")
