local helpers = require("test.helpers")
local Ai = require("ai_rithmomachia")
local concat, sort
do
  local _obj_0 = table
  concat, sort = _obj_0.concat, _obj_0.sort
end
local results = { }
local push
push = function(v)
  results[#results + 1] = v
end
local B, N = Ai.BLANC, Ai.NOIR
local nb_pieces
nb_pieces = function(ai)
  local n = 0
  for y = 1, ai.rows do
    for x = 1, ai.cols do
      if ai:piece(x, y) then
        n = n + 1
      end
    end
  end
  return n
end
local coups_vers
coups_vers = function(coups, x0, y0, x1, y1)
  local _accum_0 = { }
  local _len_0 = 1
  for _index_0 = 1, #coups do
    local c = coups[_index_0]
    if c.type == "mouvement" and c.depart[1] == x0 and c.depart[2] == y0 and c.arrivee[1] == x1 and c.arrivee[2] == y1 then
      _accum_0[_len_0] = c
      _len_0 = _len_0 + 1
    end
  end
  return _accum_0
end
local cle_victimes
cle_victimes = function(victimes)
  local t = { }
  for _index_0 = 1, #victimes do
    local v = victimes[_index_0]
    if v.pos then
      local x, y, e = v.pos[1], v.pos[2], v.etage
    else
      local x, y, e = v[1], v[2], v[3]
    end
    t[#t + 1] = (tostring(x) .. "," .. tostring(y)) .. (e and "e" .. tostring(e) or "")
  end
  sort(t)
  return concat(t, ";")
end
local coup_exact
coup_exact = function(coups, x0, y0, x1, y1, victimes)
  local cible = cle_victimes(victimes)
  local _list_0 = coups_vers(coups, x0, y0, x1, y1)
  for _index_0 = 1, #_list_0 do
    local c = _list_0[_index_0]
    if cle_victimes(c.victimes) == cible then
      return c
    end
  end
  return nil
end
local msg_coup
msg_coup = function(x0, y0, x1, y1, victimes)
  return "(" .. tostring(x0) .. "," .. tostring(y0) .. ")->(" .. tostring(x1) .. "," .. tostring(y1) .. ") victimes [" .. tostring(cle_victimes(victimes)) .. "]"
end
local verifier_victimes_legales
verifier_victimes_legales = function(ai, coups)
  for _index_0 = 1, #coups do
    local _continue_0 = false
    repeat
      local c = coups[_index_0]
      if c.type == "retour" then
        helpers.assertEqual(#c.victimes, 0, "un retour de pièce ne capture jamais (§4)")
        _continue_0 = true
        break
      end
      local p = ai:piece(c.depart[1], c.depart[2])
      helpers.assertTrue(p, "coup sans pièce au départ (" .. tostring(c.depart[1]) .. "," .. tostring(c.depart[2]) .. ")")
      local _list_0 = c.victimes
      for _index_1 = 1, #_list_0 do
        local v = _list_0[_index_1]
        local q = ai:piece(v.pos[1], v.pos[2])
        helpers.assertTrue(q, "victime annoncée absente en " .. tostring(v.pos[1]) .. "," .. tostring(v.pos[2]))
        helpers.assertNotEqual(q.couleur, p.couleur, "victime alliée en " .. tostring(v.pos[1]) .. "," .. tostring(v.pos[2]))
        if v.etage then
          helpers.assertEqual(q.forme, "pyramide", "étage annoncé sur une pièce simple")
          helpers.assertTrue(q.etages[v.etage], "étage " .. tostring(v.etage) .. " inexistant")
        end
      end
      _continue_0 = true
    until true
    if not _continue_0 then
      break
    end
  end
  return true
end
push(helpers.runTest("§1 position initiale : aucun coup du premier joueur n'a de victime", function()
  local ai = Ai.nouveau()
  helpers.assertEqual(ai.trait, N, "les Noirs commencent (§ en-tête [CSV])")
  local coups = ai:coups_complets()
  helpers.assertTrue(#coups > 0, "le premier joueur doit avoir des coups")
  for _index_0 = 1, #coups do
    local c = coups[_index_0]
    helpers.assertEqual(#c.victimes, 0, "coup (" .. tostring(c.depart[1]) .. "," .. tostring(c.depart[2]) .. ")->(" .. tostring(c.arrivee[1]) .. "," .. tostring(c.arrivee[2]) .. ") capture sur la position initiale")
  end
  return verifier_victimes_legales(ai, coups)
end))
push(helpers.runTest("§1 position initiale : cases repères lues dans rithmomachia.csv", function()
  local ai = Ai.nouveau()
  local repere
  repere = function(x, y, forme, valeur, coul)
    local p = ai:piece(x, y)
    helpers.assertTrue(p, "case (" .. tostring(x) .. "," .. tostring(y) .. ") vide")
    helpers.assertEqual(p.forme, forme, "forme en (" .. tostring(x) .. "," .. tostring(y) .. ")")
    helpers.assertEqual(p.valeur, valeur, "valeur en (" .. tostring(x) .. "," .. tostring(y) .. ")")
    return helpers.assertEqual(p.couleur, coul, "couleur en (" .. tostring(x) .. "," .. tostring(y) .. ")")
  end
  repere(1, 1, "carre", 25, B)
  repere(8, 1, "carre", 289, B)
  repere(1, 16, "carre", 361, N)
  repere(8, 16, "carre", 49, N)
  local pyr = ai:piece(7, 2)
  helpers.assertTrue(pyr, "la pyramide du camp B (blanche pour le moteur) doit être en (7,2)")
  helpers.assertEqual(pyr.forme, "pyramide", "(7,2) doit porter la pyramide du camp B")
  helpers.assertEqual(#pyr.etages, 6, "la pyramide du camp B a 6 étages (91)")
  local total = 0
  local _list_0 = pyr.etages
  for _index_0 = 1, #_list_0 do
    local e = _list_0[_index_0]
    total = total + e.valeur
  end
  helpers.assertEqual(total, 91, "valeur totale de la pyramide du camp B")
  for i, v in ipairs({
    2,
    4,
    6,
    8
  }) do
    repere(2 + i, 4, "rond", v, B)
  end
end))
push(helpers.runTest("§1 position initiale : jouer puis annuler rend le plateau et le hachage intacts", function()
  local ai = Ai.nouveau()
  local n0 = nb_pieces(ai)
  local avant = ai:exporter()
  local h1, h2 = ai:hachage()
  local _list_0 = ai:coups_complets()
  for _index_0 = 1, #_list_0 do
    local c = _list_0[_index_0]
    ai:jouer(c)
    helpers.assertEqual(nb_pieces(ai), n0, "une pièce a disparu après (" .. tostring(c.depart[1]) .. "," .. tostring(c.depart[2]) .. ")->(" .. tostring(c.arrivee[1]) .. "," .. tostring(c.arrivee[2]) .. ") (encerclement indu ?)")
    ai:annuler()
    helpers.assertEqual(ai:exporter(), avant, "l'annulation de (" .. tostring(c.depart[1]) .. "," .. tostring(c.depart[2]) .. ")->(" .. tostring(c.arrivee[1]) .. "," .. tostring(c.arrivee[2]) .. ") ne restaure pas l'état")
    local a1, a2 = ai:hachage()
    helpers.assertEqual(a1, h1, "hachage h1 non restauré")
    helpers.assertEqual(a2, h2, "hachage h2 non restauré")
  end
end))
push(helpers.runTest("§1 position initiale : le triangle 12 de (7,14) a 4 coups sans victime", function()
  local ai = Ai.nouveau()
  local p = ai:piece(7, 14)
  helpers.assertTrue(p, "le triangle 12 doit être en (7,14)")
  helpers.assertEqual(p.forme, "triangle", "(7,14) doit porter un triangle")
  helpers.assertEqual(p.valeur, 12, "(7,14) doit porter la valeur 12")
  local attends = {
    {
      7,
      12
    },
    {
      6,
      12
    },
    {
      8,
      12
    },
    {
      6,
      16
    }
  }
  local coups = ai:coups_complets()
  for _index_0 = 1, #attends do
    local a = attends[_index_0]
    helpers.assertTrue(coup_exact(coups, 7, 14, a[1], a[2], { }), "coup manquant " .. msg_coup(7, 14, a[1], a[2], { }))
  end
  for _index_0 = 1, #coups do
    local _continue_0 = false
    repeat
      local c = coups[_index_0]
      if not (c.type == "mouvement" and c.depart[1] == 7 and c.depart[2] == 14) then
        _continue_0 = true
        break
      end
      helpers.assertEqual(#c.victimes, 0, "le triangle 12 capture au premier tour vers " .. tostring(c.arrivee[1]) .. "," .. tostring(c.arrivee[2]))
      _continue_0 = true
    until true
    if not _continue_0 then
      break
    end
  end
end))
push(helpers.runTest("§2.6 encerclement (négatif) : bloquée par ses alliées, elle n'est pas capturée", function()
  local ai = Ai.vide()
  ai:placer("rond", N, 9, 1, 1)
  ai:placer("rond", N, 4, 2, 2)
  ai:placer("carre", B, 25, 5, 5)
  ai.trait = B
  verifier_victimes_legales(ai, ai:coups_complets())
  local c = coup_exact(ai:coups_complets(), 5, 5, 5, 8, { })
  helpers.assertTrue(c, "le carré blanc (5,5)->(5,8) doit exister")
  ai:jouer(c)
  helpers.assertTrue(ai:piece(1, 1), "un rond bloqué par ses alliées ne doit pas être encerclé")
  return helpers.assertTrue(ai:piece(2, 2), "l'allié bloqueur ne doit pas être capturé")
end))
push(helpers.runTest("§2.6 encerclement (positif) : bloquée par un adverse et le bord, elle est capturée", function()
  local ai = Ai.vide()
  ai:placer("rond", N, 9, 1, 1)
  ai:placer("rond", B, 4, 2, 2)
  ai:placer("carre", B, 25, 5, 5)
  ai.trait = B
  local c = coup_exact(ai:coups_complets(), 5, 5, 5, 8, { })
  helpers.assertTrue(c, "le carré blanc (5,5)->(5,8) doit exister")
  ai:jouer(c)
  helpers.assertFalse(ai:piece(1, 1), "le rond noir du coin doit être capturé par encerclement")
  helpers.assertTrue(ai:piece(2, 2), "la pièce blanche bloqueuse reste sur le plateau")
  return helpers.assertEqual(ai:piece(2, 2).couleur, B, "la pièce blanche ne change pas de camp")
end))
push(helpers.runTest("§2.6 encerclement (positif) : entourée de toutes parts par des adverses", function()
  local ai = Ai.vide()
  ai:placer("rond", N, 9, 4, 4)
  local _list_0 = {
    {
      3,
      3
    },
    {
      5,
      3
    },
    {
      3,
      5
    },
    {
      5,
      5
    }
  }
  for _index_0 = 1, #_list_0 do
    local p = _list_0[_index_0]
    ai:placer("rond", B, 2, p[1], p[2])
  end
  ai:placer("carre", B, 25, 1, 12)
  ai.trait = B
  local c = coup_exact(ai:coups_complets(), 1, 12, 1, 15, { })
  helpers.assertTrue(c, "le carré blanc (1,12)->(1,15) doit exister")
  ai:jouer(c)
  return helpers.assertFalse(ai:piece(4, 4), "le rond noir entouré doit être capturé")
end))
local arrivees
arrivees = function(ai)
  local res = { }
  local _list_0 = ai:coups_complets()
  for _index_0 = 1, #_list_0 do
    local c = _list_0[_index_0]
    if c.type == "mouvement" then
      res[#res + 1] = {
        c.arrivee[1],
        c.arrivee[2]
      }
    end
  end
  return res
end
local contient
contient = function(liste, x, y)
  for _index_0 = 1, #liste do
    local p = liste[_index_0]
    if p[1] == x and p[2] == y then
      return true
    end
  end
  return false
end
push(helpers.runTest("§1 rond : exactement 1 case en diagonale, rien d'autre", function()
  local ai = Ai.vide()
  ai:placer("rond", B, 4, 4, 8)
  ai.trait = B
  local d = arrivees(ai)
  helpers.assertEqual(#d, 4, "un rond isolé doit avoir exactement 4 coups")
  local _list_0 = {
    {
      3,
      7
    },
    {
      5,
      7
    },
    {
      3,
      9
    },
    {
      5,
      9
    }
  }
  for _index_0 = 1, #_list_0 do
    local p = _list_0[_index_0]
    helpers.assertTrue(contient(d, p[1], p[2]), "diagonale manquante " .. tostring(p[1]) .. "," .. tostring(p[2]))
  end
  helpers.assertFalse(contient(d, 4, 5), "un rond ne va pas orthogonalement")
  return helpers.assertFalse(contient(d, 6, 10), "un rond n'a pas de saut irrégulier")
end))
push(helpers.runTest("§1 triangle : 2 cases orthogonales + 8 sauts de cavalier", function()
  local ai = Ai.vide()
  ai:placer("triangle", B, 9, 4, 8)
  ai.trait = B
  local d = arrivees(ai)
  local reg = {
    {
      4,
      6
    },
    {
      4,
      10
    },
    {
      2,
      8
    },
    {
      6,
      8
    }
  }
  local irr = {
    {
      3,
      6
    },
    {
      5,
      6
    },
    {
      3,
      10
    },
    {
      5,
      10
    },
    {
      2,
      7
    },
    {
      6,
      7
    },
    {
      2,
      9
    },
    {
      6,
      9
    }
  }
  for _index_0 = 1, #reg do
    local p = reg[_index_0]
    helpers.assertTrue(contient(d, p[1], p[2]), "régulier manquant " .. tostring(p[1]) .. "," .. tostring(p[2]))
  end
  for _index_0 = 1, #irr do
    local p = irr[_index_0]
    helpers.assertTrue(contient(d, p[1], p[2]), "saut de cavalier manquant " .. tostring(p[1]) .. "," .. tostring(p[2]))
  end
  helpers.assertEqual(#d, 12, "12 coups attendus (4 réguliers + 8 sauts)")
  return helpers.assertFalse(contient(d, 4, 5), "le triangle ne va pas à 3 cases")
end))
push(helpers.runTest("§1 carré : 3 cases orthogonales + 8 sauts de chameau", function()
  local ai = Ai.vide()
  ai:placer("carre", B, 25, 4, 8)
  ai.trait = B
  local d = arrivees(ai)
  local reg = {
    {
      4,
      5
    },
    {
      4,
      11
    },
    {
      1,
      8
    },
    {
      7,
      8
    }
  }
  local irr = {
    {
      3,
      5
    },
    {
      5,
      5
    },
    {
      3,
      11
    },
    {
      5,
      11
    },
    {
      1,
      7
    },
    {
      7,
      7
    },
    {
      1,
      9
    },
    {
      7,
      9
    }
  }
  for _index_0 = 1, #reg do
    local p = reg[_index_0]
    helpers.assertTrue(contient(d, p[1], p[2]), "régulier manquant " .. tostring(p[1]) .. "," .. tostring(p[2]))
  end
  for _index_0 = 1, #irr do
    local p = irr[_index_0]
    helpers.assertTrue(contient(d, p[1], p[2]), "saut de chameau manquant " .. tostring(p[1]) .. "," .. tostring(p[2]))
  end
  helpers.assertEqual(#d, 12, "12 coups attendus (4 réguliers + 8 sauts)")
  return helpers.assertFalse(contient(d, 4, 9), "le carré ne glisse pas de 1 case")
end))
push(helpers.runTest("§1 mouvement irrégulier : il saute par-dessus les pièces", function()
  local ai = Ai.vide()
  ai:placer("triangle", B, 5, 4, 8)
  ai:placer("rond", B, 2, 3, 7)
  ai:placer("rond", B, 3, 4, 7)
  ai.trait = B
  local d = arrivees(ai)
  helpers.assertTrue(contient(d, 3, 6), "le saut de cavalier doit passer par-dessus les pièces")
  local ai2 = Ai.vide()
  ai2:placer("carre", B, 5, 4, 8)
  ai2:placer("rond", B, 2, 3, 7)
  ai2.trait = B
  return helpers.assertTrue(contient(arrivees(ai2), 3, 5), "le saut 3+1 du carré doit passer par-dessus une pièce voisine")
end))
push(helpers.runTest("§1 mouvement régulier : il ne saute pas une case occupée", function()
  local ai = Ai.vide()
  ai:placer("carre", B, 25, 4, 8)
  ai:placer("rond", B, 2, 4, 6)
  ai.trait = B
  local d = arrivees(ai)
  helpers.assertFalse(contient(d, 4, 5), "le glissement de 3 cases doit être bloqué")
  helpers.assertTrue(contient(d, 4, 11), "l'autre glissement de 3 cases reste libre")
  local ai2 = Ai.vide()
  ai2:placer("carre", B, 25, 4, 8)
  ai2:placer("rond", N, 2, 4, 6)
  ai2.trait = B
  return helpers.assertFalse(contient(arrivees(ai2), 4, 5), "une pièce adverse intermédiaire bloque le glissement")
end))
push(helpers.runTest("§1 arrivée occupée : interdite, alliée comme adverse", function()
  local ai = Ai.vide()
  ai:placer("rond", B, 4, 4, 8)
  ai:placer("rond", B, 5, 3, 7)
  ai:placer("rond", N, 5, 5, 9)
  ai.trait = B
  local coups = ai:coups_complets()
  helpers.assertFalse(#coups_vers(coups, 4, 8, 3, 7) > 0, "on ne peut pas atterrir sur une pièce alliée")
  helpers.assertFalse(#coups_vers(coups, 4, 8, 5, 9) > 0, "on ne peut pas atterrir sur une pièce adverse (la capture est à distance)")
  return verifier_victimes_legales(ai, coups)
end))
push(helpers.runTest("§1 mouvement irrégulier : jamais de victime, même à portée de capture", function()
  local ai = Ai.vide()
  ai:placer("triangle", B, 5, 4, 8)
  ai:placer("rond", N, 5, 5, 4)
  ai.trait = B
  local c = coup_exact(ai:coups_complets(), 4, 8, 5, 6, { })
  helpers.assertTrue(c, "le saut de cavalier (4,8)->(5,6) doit exister, sans victime")
  return verifier_victimes_legales(ai, ai:coups_complets())
end))
push(helpers.runTest("§1 pyramide : union des mouvements de ses étages", function()
  local ai = Ai.vide()
  ai:placer_pyramide(B, 4, 8, {
    {
      forme = "rond",
      valeur = 4
    },
    {
      forme = "carre",
      valeur = 9
    }
  })
  ai.trait = B
  local d = arrivees(ai)
  local _list_0 = {
    {
      3,
      7
    },
    {
      5,
      7
    },
    {
      3,
      9
    },
    {
      5,
      9
    }
  }
  for _index_0 = 1, #_list_0 do
    local p = _list_0[_index_0]
    helpers.assertTrue(contient(d, p[1], p[2]), "rond manquant " .. tostring(p[1]) .. "," .. tostring(p[2]))
  end
  local _list_1 = {
    {
      4,
      5
    },
    {
      4,
      11
    },
    {
      1,
      8
    },
    {
      7,
      8
    }
  }
  for _index_0 = 1, #_list_1 do
    local p = _list_1[_index_0]
    helpers.assertTrue(contient(d, p[1], p[2]), "carré manquant " .. tostring(p[1]) .. "," .. tostring(p[2]))
  end
  helpers.assertTrue(contient(d, 3, 5), "saut de chameau manquant (3,5)")
  return helpers.assertEqual(#d, 16, "16 coups attendus (8 réguliers + 8 sauts)")
end))
push(helpers.runTest("§2.1 rencontre : valeurs égales à portée régulière exacte", function()
  local ai = Ai.vide()
  ai:placer("rond", B, 5, 3, 3)
  ai:placer("rond", N, 5, 5, 5)
  ai.trait = B
  local coups = ai:coups_complets()
  verifier_victimes_legales(ai, coups)
  helpers.assertTrue(coup_exact(coups, 3, 3, 4, 4, {
    {
      5,
      5
    }
  }), "rencontre 5/5 manquante : " .. msg_coup(3, 3, 4, 4, {
    {
      5,
      5
    }
  }))
  return helpers.assertTrue(coup_exact(coups, 3, 3, 4, 4, { }), "le coup sans capture doit aussi être généré")
end))
push(helpers.runTest("§2.1 rencontre (négatif) : hors de la portée régulière exacte", function()
  local ai = Ai.vide()
  ai:placer("rond", B, 5, 3, 3)
  ai:placer("rond", N, 5, 7, 7)
  ai.trait = B
  local c = coup_exact(ai:coups_complets(), 3, 3, 4, 4, { })
  helpers.assertTrue(c, "le coup (3,3)->(4,4) doit exister")
  helpers.assertFalse(coup_exact(ai:coups_complets(), 3, 3, 4, 4, {
    {
      7,
      7
    }
  }), "un rond ne capture pas à 2 cases en diagonale")
  local ai2 = Ai.vide()
  ai2:placer("triangle", B, 5, 4, 8)
  ai2:placer("triangle", N, 5, 5, 8)
  ai2.trait = B
  return helpers.assertFalse(coup_exact(ai2:coups_complets(), 4, 8, 6, 8, {
    {
      5,
      8
    }
  }), "un triangle capture à 2 cases orthogonalement, pas à 1")
end))
local embuche
embuche = function(v1, v2)
  local ai = Ai.vide()
  ai:placer("rond", B, v1, 2, 2)
  ai:placer("rond", B, v2, 5, 5)
  ai:placer("rond", N, 12, 4, 4)
  ai.trait = B
  return ai
end
push(helpers.runTest("§2.2 embûche : somme 8 + 4 = 12", function()
  local ai = embuche(8, 4)
  local coups = ai:coups_complets()
  verifier_victimes_legales(ai, coups)
  return helpers.assertTrue(coup_exact(coups, 2, 2, 3, 3, {
    {
      4,
      4
    }
  }), "embûche 8+4=12 manquante")
end))
push(helpers.runTest("§2.2 embûche : différence 20 - 8 = 12", function()
  local coups = (embuche(20, 8)):coups_complets()
  return helpers.assertTrue(coup_exact(coups, 2, 2, 3, 3, {
    {
      4,
      4
    }
  }), "embûche |20-8|=12 manquante")
end))
push(helpers.runTest("§2.2 embûche : produit 3 * 4 = 12", function()
  local coups = (embuche(3, 4)):coups_complets()
  return helpers.assertTrue(coup_exact(coups, 2, 2, 3, 3, {
    {
      4,
      4
    }
  }), "embûche 3*4=12 manquante")
end))
push(helpers.runTest("§2.2 embûche : quotient 24 / 2 = 12", function()
  local coups = (embuche(24, 2)):coups_complets()
  return helpers.assertTrue(coup_exact(coups, 2, 2, 3, 3, {
    {
      4,
      4
    }
  }), "embûche 24/2=12 manquante")
end))
push(helpers.runTest("§2.2 embûche (négatif) : alliée dont le chemin est bouché", function()
  local ai = Ai.vide()
  ai:placer("carre", B, 8, 1, 5)
  ai:placer("carre", B, 4, 4, 11)
  ai:placer("carre", N, 12, 4, 8)
  ai.trait = B
  helpers.assertTrue(coup_exact(ai:coups_complets(), 1, 5, 4, 5, {
    {
      4,
      8
    }
  }), "contrôle : embûche 8+4=12 doit capturer quand le chemin est libre")
  local ai2 = Ai.vide()
  ai2:placer("carre", B, 8, 1, 5)
  ai2:placer("carre", B, 4, 4, 11)
  ai2:placer("carre", B, 2, 4, 10)
  ai2:placer("carre", N, 12, 4, 8)
  ai2.trait = B
  local coups = ai2:coups_complets()
  verifier_victimes_legales(ai2, coups)
  helpers.assertTrue(coup_exact(coups, 1, 5, 4, 5, { }), "le coup (1,5)->(4,5) doit exister, sans capture")
  return helpers.assertFalse(coup_exact(coups, 1, 5, 4, 5, {
    {
      4,
      8
    }
  }), "P2 n'est plus à un mouvement régulier de V : pas d'embûche")
end))
push(helpers.runTest("§2.3 assaut : sur une ligne, 24 = 12 × 2 cases vides", function()
  local ai = Ai.vide()
  ai:placer("carre", B, 24, 1, 4)
  ai:placer("carre", N, 12, 1, 10)
  ai.trait = B
  local coups = ai:coups_complets()
  verifier_victimes_legales(ai, coups)
  return helpers.assertTrue(coup_exact(coups, 1, 4, 1, 7, {
    {
      1,
      10
    }
  }), "assaut en ligne manquant : " .. msg_coup(1, 4, 1, 7, {
    {
      1,
      10
    }
  }))
end))
push(helpers.runTest("§2.3 assaut : en diagonale, 36 = 12 × 3 cases vides", function()
  local ai = Ai.vide()
  ai:placer("rond", B, 36, 4, 4)
  ai:placer("rond", N, 12, 1, 1)
  ai.trait = B
  local coups = ai:coups_complets()
  return helpers.assertTrue(coup_exact(coups, 4, 4, 5, 5, {
    {
      1,
      1
    }
  }), "assaut diagonal 36=12*3 manquant")
end))
push(helpers.runTest("§2.3 assaut (négatif) : une case intermédiaire occupée annule", function()
  local ai = Ai.vide()
  ai:placer("rond", B, 36, 4, 4)
  ai:placer("rond", N, 12, 1, 1)
  ai:placer("rond", B, 7, 3, 3)
  ai.trait = B
  return helpers.assertFalse(coup_exact(ai:coups_complets(), 4, 4, 5, 5, {
    {
      1,
      1
    }
  }), "l'assaut exige que toutes les cases intermédiaires soient vides")
end))
push(helpers.runTest("§2.3 assaut (négatif) : pièces non alignées", function()
  local ai = Ai.vide()
  ai:placer("rond", B, 36, 4, 4)
  ai:placer("rond", N, 12, 2, 1)
  ai.trait = B
  return helpers.assertFalse(coup_exact(ai:coups_complets(), 4, 4, 5, 5, {
    {
      2,
      1
    }
  }), "un assaut exige un alignement (ligne, colonne ou diagonale)")
end))
push(helpers.runTest("§2.4 puissance : 4² = 16 à 2 cases vides", function()
  local ai = Ai.vide()
  ai:placer("carre", B, 4, 1, 4)
  ai:placer("carre", N, 16, 1, 10)
  ai.trait = B
  local coups = ai:coups_complets()
  verifier_victimes_legales(ai, coups)
  return helpers.assertTrue(coup_exact(coups, 1, 4, 1, 7, {
    {
      1,
      10
    }
  }), "puissance 4^2=16 manquante")
end))
push(helpers.runTest("§2.4 puissance (négatif) : la valeur 1 n'est jamais une base", function()
  local ai = Ai.vide()
  ai:placer("carre", B, 1, 1, 3)
  ai:placer("carre", N, 1, 1, 10)
  ai.trait = B
  return helpers.assertFalse(coup_exact(ai:coups_complets(), 1, 3, 1, 6, {
    {
      1,
      10
    }
  }), "1^d == 1 est vrai pour tout d, exclu de la puissance (§2.4 DÉCISION)")
end))
local progression
progression = function(v1, v2, vv)
  local ai = Ai.vide()
  ai:placer("rond", B, v1, 2, 2)
  ai:placer("rond", B, v2, 5, 5)
  ai:placer("rond", N, vv, 4, 4)
  ai.trait = B
  return ai
end
push(helpers.runTest("§2.5 progression arithmétique : 2, 5, 8", function()
  local ai = progression(2, 8, 5)
  local coups = ai:coups_complets()
  verifier_victimes_legales(ai, coups)
  return helpers.assertTrue(coup_exact(coups, 2, 2, 3, 3, {
    {
      4,
      4
    }
  }), "progression arithmétique 2,5,8 manquante")
end))
push(helpers.runTest("§2.5 progression géométrique : 2, 4, 8", function()
  local coups = (progression(2, 8, 4)):coups_complets()
  return helpers.assertTrue(coup_exact(coups, 2, 2, 3, 3, {
    {
      4,
      4
    }
  }), "progression géométrique 2,4,8 manquante")
end))
push(helpers.runTest("§2.5 progression harmonique : 3, 4, 6", function()
  local coups = (progression(3, 6, 4)):coups_complets()
  return helpers.assertTrue(coup_exact(coups, 2, 2, 3, 3, {
    {
      4,
      4
    }
  }), "progression harmonique 3,4,6 manquante")
end))
push(helpers.runTest("§2.5 progression (négatif) : 2, 5, 9 n'est d'aucun des trois types", function()
  local coups = (progression(2, 9, 5)):coups_complets()
  return helpers.assertFalse(coup_exact(coups, 2, 2, 3, 3, {
    {
      4,
      4
    }
  }), "2,5,9 ne forme ni progression arithmétique, ni géométrique, ni harmonique")
end))
push(helpers.runTest("§2.9 pyramide victime : capture en bloc, valeur = somme des étages", function()
  local ai = Ai.vide()
  ai:placer("rond", B, 52, 3, 3)
  ai:placer_pyramide(N, 5, 5, {
    {
      forme = "rond",
      valeur = 16
    },
    {
      forme = "carre",
      valeur = 36
    }
  })
  ai.trait = B
  local coups = ai:coups_complets()
  verifier_victimes_legales(ai, coups)
  local c = coup_exact(coups, 3, 3, 4, 4, {
    {
      5,
      5
    }
  })
  helpers.assertTrue(c, "la capture en bloc 52 manque")
  ai:jouer(c)
  helpers.assertFalse(ai:piece(5, 5), "la capture en bloc retire la pyramide entière")
  return helpers.assertEqual(#ai.reserve[B], 1, "la pyramide en bloc rejoint la réserve comme une pièce")
end))
push(helpers.runTest("§2.9 pyramide victime : capture par étage, valeur de l'étage", function()
  local ai = Ai.vide()
  ai:placer("rond", B, 16, 3, 3)
  ai:placer_pyramide(N, 5, 5, {
    {
      forme = "rond",
      valeur = 16
    },
    {
      forme = "carre",
      valeur = 36
    }
  })
  ai.trait = B
  local coups = ai:coups_complets()
  verifier_victimes_legales(ai, coups)
  local c = coup_exact(coups, 3, 3, 4, 4, {
    {
      5,
      5,
      1
    }
  })
  helpers.assertTrue(c, "la capture de l'étage 16 manque")
  ai:jouer(c)
  local p = ai:piece(5, 5)
  helpers.assertTrue(p, "la pyramide doit subsister après la perte d'un étage")
  helpers.assertEqual(p.forme, "pyramide", "la pièce reste une pyramide")
  helpers.assertEqual(#p.etages, 1, "un seul étage doit rester")
  helpers.assertEqual(p.etages[1].valeur, 36, "c'est l'étage 36 qui reste")
  return helpers.assertEqual(ai.reserve[B][1].valeur, 16, "l'étage capturé rejoint la réserve")
end))
push(helpers.runTest("§4 retour de pièce : posée dans sa moitié propre, sans capture", function()
  local ai = Ai.vide()
  ai:donner_reserve(B, "rond", 5)
  ai:placer("rond", N, 5, 4, 5)
  ai.trait = B
  local coups = ai:coups_complets()
  verifier_victimes_legales(ai, coups)
  for _index_0 = 1, #coups do
    local _continue_0 = false
    repeat
      local c = coups[_index_0]
      if not (c.type == "retour") then
        _continue_0 = true
        break
      end
      helpers.assertTrue(c.arrivee[2] <= 8, "un retour blanc doit rester dans y <= 8")
      helpers.assertEqual(#c.victimes, 0, "un retour ne capture jamais")
      helpers.assertTrue(not ai:piece(c.arrivee[1], c.arrivee[2]), "un retour doit viser une case libre")
      _continue_0 = true
    until true
    if not _continue_0 then
      break
    end
  end
  local c = nil
  for _index_0 = 1, #coups do
    local x = coups[_index_0]
    if x.type == "retour" and x.arrivee[1] == 3 and x.arrivee[2] == 4 then
      c = x
    end
  end
  helpers.assertTrue(c, "le retour en (3,4) doit être proposé")
  ai:jouer(c)
  local p = ai:piece(3, 4)
  helpers.assertTrue(p, "la pièce retournée doit être posée")
  helpers.assertEqual(p.couleur, B, "la pièce retournée prend la couleur du joueur")
  helpers.assertEqual(p.valeur, 5, "la valeur de la pièce est conservée")
  helpers.assertTrue(ai:piece(4, 5), "le retour ne capture jamais la pièce voisine")
  return helpers.assertEqual(#ai.reserve[B], 0, "la réserve est débitée par le retour")
end))
push(helpers.runTest("§4 retour décodé : coup_legal substitue la vraie pièce de réserve", function()
  local ai = Ai.vide()
  ai:donner_reserve(N, "rond", 3)
  ai:donner_reserve(N, "rond", 5)
  ai.trait = N
  local c = Ai.decodage_coup("+e10=2R5")
  helpers.assertTrue(c, "le codage de retour se décode")
  helpers.assertNotEqual(c.choix.entry, ai.reserve[N][2], "la pièce décodée est une copie")
  helpers.assertTrue(ai:coup_legal(c), "le retour décodé est accepté")
  helpers.assertEqual(c.choix.entry, ai.reserve[N][2], "substitution par la vraie pièce de réserve")
  local avant = #ai.reserve[N]
  ai:jouer(c)
  helpers.assertEqual(#ai.reserve[N], avant - 1, "la réserve est débitée par le retour")
  helpers.assertEqual(ai.reserve[N][1].valeur, 3, "c'est bien le rond 5 qui a été retiré")
  local p = ai:piece(4, 10)
  helpers.assertTrue(p, "la pièce est posée en (4,10)")
  helpers.assertEqual(p.valeur, 5, "avec sa valeur")
  return helpers.assertEqual(p.couleur, N, "et la couleur du joueur")
end))
push(helpers.runTest("§4 retour de pièce : aucune capture, encerclement compris", function()
  local ai = Ai.vide()
  ai:donner_reserve(B, "rond", 2)
  ai:placer("rond", N, 9, 4, 4)
  local _list_0 = {
    {
      3,
      3
    },
    {
      5,
      3
    },
    {
      3,
      5
    }
  }
  for _index_0 = 1, #_list_0 do
    local p = _list_0[_index_0]
    ai:placer("rond", B, 4, p[1], p[2])
  end
  ai.trait = B
  local c = nil
  local _list_1 = ai:coups_complets()
  for _index_0 = 1, #_list_1 do
    local x = _list_1[_index_0]
    if x.type == "retour" and x.arrivee[1] == 5 and x.arrivee[2] == 5 then
      c = x
    end
  end
  helpers.assertTrue(c, "le retour en (5,5) doit être proposé")
  ai:jouer(c)
  return helpers.assertTrue(ai:piece(4, 4), "un retour ne capture jamais, même s'il ferme un encerclement (§4)")
end))
push(helpers.runTest("§4 annulation : après une capture, l'état est restauré à l'identique", function()
  local ai = Ai.vide()
  ai:placer("rond", B, 5, 3, 3)
  ai:placer("rond", N, 5, 5, 5)
  ai.trait = B
  local avant = ai:exporter()
  local h1, h2 = ai:hachage()
  local n0 = nb_pieces(ai)
  local c = coup_exact(ai:coups_complets(), 3, 3, 4, 4, {
    {
      5,
      5
    }
  })
  helpers.assertTrue(c, "la rencontre (3,3)->(4,4) doit exister")
  ai:jouer(c)
  helpers.assertEqual(nb_pieces(ai), n0 - 1, "la victime doit être retirée du plateau")
  helpers.assertEqual(#ai.reserve[B], 1, "la victime doit rejoindre la réserve")
  ai:annuler()
  helpers.assertEqual(nb_pieces(ai), n0, "l'annulation doit remettre la victime sur le plateau")
  helpers.assertTrue(ai:piece(5, 5), "la victime doit revenir à sa case")
  helpers.assertEqual(ai:piece(5, 5).couleur, N, "la victime doit retrouver sa couleur")
  helpers.assertTrue(ai:piece(3, 3), "la pièce jouée doit revenir à son départ")
  helpers.assertFalse(ai:piece(4, 4), "la case d'arrivée doit être vidée")
  helpers.assertEqual(#ai.reserve[B], 0, "la réserve doit être vidée")
  helpers.assertEqual(ai:exporter(), avant, "l'état complet doit être restauré")
  local a1, a2 = ai:hachage()
  helpers.assertEqual(a1, h1, "hachage h1 non restauré")
  return helpers.assertEqual(a2, h2, "hachage h2 non restauré")
end))
if not helpers.report(results) then
  os.exit(1)
end
return print("All tests passed")
