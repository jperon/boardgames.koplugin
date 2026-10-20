local helpers = require("test.helpers")
local Moteur = require("ai_rithmomachia")
local results = { }
local push
push = function(v)
  results[#results + 1] = v
end
local B, N = Moteur.BLANC, Moteur.NOIR
local partie
partie = function(trait)
  local j = Moteur.vide()
  j.trait = trait or B
  return j
end
local coup
coup = function(depart, arrivee, opts)
  if opts == nil then
    opts = { }
  end
  return {
    type = "mouvement",
    depart = depart,
    arrivee = arrivee,
    victimes = opts.victimes or { },
    victimes_avant = opts.victimes_avant or { },
    relais = opts.relais,
    choix = { }
  }
end
local pos
pos = function(x, y, etage)
  return {
    pos = {
      x,
      y
    },
    etage = etage
  }
end
local option
option = function(liste, x, y, etage)
  for _index_0 = 1, #liste do
    local o = liste[_index_0]
    if o.pos[1] == x and o.pos[2] == y and (o.etage or nil) == (etage or nil) then
      return true
    end
  end
  return false
end
local vers
vers = function(coups, x0, y0, x1, y1)
  local res = { }
  for _index_0 = 1, #coups do
    local c = coups[_index_0]
    if c.type == "mouvement" and c.depart[1] == x0 and c.depart[2] == y0 and c.arrivee[1] == x1 and c.arrivee[2] == y1 then
      res[#res + 1] = c
    end
  end
  return res
end
push(helpers.runTest("§2.11 : coup sans victime possible quand une capture existe", function()
  local j = partie(B)
  j:placer("rond", B, 5, 4, 4)
  j:placer("rond", N, 5, 6, 6)
  local l = vers(j:coups(), 4, 4, 5, 5)
  local avec
  do
    local _accum_0 = { }
    local _len_0 = 1
    for _index_0 = 1, #l do
      local c = l[_index_0]
      if #c.victimes > 0 then
        _accum_0[_len_0] = c
        _len_0 = _len_0 + 1
      end
    end
    avec = _accum_0
  end
  local sans
  do
    local _accum_0 = { }
    local _len_0 = 1
    for _index_0 = 1, #l do
      local c = l[_index_0]
      if #c.victimes == 0 then
        _accum_0[_len_0] = c
        _len_0 = _len_0 + 1
      end
    end
    sans = _accum_0
  end
  helpers.assertEqual(#avec, 1, "la prise est generee (recherche)")
  helpers.assertEqual(#sans, 1, "le coup sans victime aussi (recherche)")
  local apres = j:captures_apres({
    4,
    4
  }, {
    5,
    5
  })
  helpers.assertEqual(#apres, 1, "une case de victime a l'arrivee")
  helpers.assertTrue(option(apres, 6, 6), "la victime est le rond noir")
  helpers.assertTrue(j:coup_legal(coup({
    4,
    4
  }, {
    5,
    5
  })), "sans victime : legal")
  return helpers.assertTrue(j:coup_legal(coup({
    4,
    4
  }, {
    5,
    5
  }, {
    victimes = {
      pos(6, 6)
    }
  })), "avec victime : legal")
end))
push(helpers.runTest("§2.11 : sous-ensemble de victimes accepte et joue", function()
  local j = partie(B)
  j:placer("rond", B, 5, 4, 4)
  j:placer("rond", N, 5, 4, 6)
  j:placer("rond", N, 5, 6, 6)
  local apres = j:captures_apres({
    4,
    4
  }, {
    5,
    5
  })
  helpers.assertEqual(#apres, 2, "deux cases de victime")
  local n = 0
  local _list_0 = vers(j:coups_complets(), 4, 4, 5, 5)
  for _index_0 = 1, #_list_0 do
    local c = _list_0[_index_0]
    n = n + 1
    helpers.assertTrue(j:coup_legal(c), "chaque sous-ensemble est legal")
  end
  helpers.assertEqual(n, 4, "quatre sous-ensembles (dont l'ensemble vide)")
  local c = coup({
    4,
    4
  }, {
    5,
    5
  }, {
    victimes = {
      pos(4, 6)
    }
  })
  helpers.assertTrue(j:coup_legal(c), "sous-ensemble choisi legal")
  local avant = j:piece(6, 6)
  local h1, h2 = j:hachage()
  local etat = j:exporter()
  j:jouer(c)
  helpers.assertFalse(j:piece(4, 6), "la victime choisie est retiree")
  helpers.assertTrue(j:piece(6, 6) == avant, "l'autre victime reste en place")
  helpers.assertEqual(j:piece(5, 5).valeur, 5, "la piece a bien bouge")
  j:annuler()
  local h1b, h2b = j:hachage()
  helpers.assertEqual(h1, h1b, "hachage h1 restaure")
  helpers.assertEqual(h2, h2b, "hachage h2 restaure")
  return helpers.assertEqual(j:exporter(), etat, "etat restaure a l'identique")
end))
push(helpers.runTest("§2.11 : victime illegale refusee", function()
  local j = partie(B)
  j:placer("rond", B, 5, 4, 4)
  j:placer("rond", N, 5, 6, 6)
  j:placer("rond", N, 9, 1, 1)
  helpers.assertFalse(j:coup_legal(coup({
    4,
    4
  }, {
    5,
    5
  }, {
    victimes = {
      pos(1, 1)
    }
  })), "victime hors de portee refusee (ni rencontre, ni assaut, ni puissance)")
  helpers.assertFalse(j:coup_legal(coup({
    4,
    4
  }, {
    5,
    5
  }, {
    victimes = {
      pos(7, 7)
    }
  })), "case vide refusee")
  helpers.assertFalse(j:coup_legal(coup({
    4,
    4
  }, {
    5,
    5
  }, {
    victimes = {
      pos(6, 6, 1)
    }
  })), "etage d'une piece simple refuse")
  helpers.assertFalse(j:coup_legal(coup({
    4,
    4
  }, {
    5,
    5
  }, {
    victimes = {
      pos(6, 6),
      pos(6, 6)
    }
  })), "deux lectures de la meme case refusees")
  j:placer("rond", B, 5, 5, 3)
  helpers.assertFalse(j:coup_legal(coup({
    4,
    4
  }, {
    3,
    3
  }, {
    victimes = {
      pos(5, 3)
    }
  })), "victime alliee refusee")
  return helpers.assertFalse(j:coup_legal(coup({
    4,
    4
  }, {
    3,
    3
  }, {
    victimes = {
      pos(6, 6)
    }
  })), "victime capturable ailleurs qu'a l'arrivee refusee")
end))
push(helpers.runTest("§2.12 : capture avant, relais, regulier, capture apres", function()
  local j = partie(B)
  j:placer("rond", B, 5, 4, 4)
  j:placer("rond", N, 5, 5, 5)
  j:placer("rond", N, 5, 7, 7)
  local avant = j:captures_avant({
    4,
    4
  })
  helpers.assertEqual(#avant, 1, "une seule victime avant (rencontre depuis la case actuelle)")
  helpers.assertTrue(option(avant, 5, 5), "la victime avant est le rond de (5,5)")
  helpers.assertFalse(option(avant, 7, 7), "(7,7) n'est pas menacable sans bouger")
  local dests = j:destinations({
    4,
    4
  }, {
    5,
    5
  })
  helpers.assertTrue(#dests > 0, "le relais ouvre des destinations")
  for _index_0 = 1, #dests do
    local d = dests[_index_0]
    helpers.assertTrue(d.regulier, "avec relais : reguliers seulement (" .. tostring(d.x) .. "," .. tostring(d.y) .. ")")
  end
  local atteint
  do
    local _accum_0 = { }
    local _len_0 = 1
    for _index_0 = 1, #dests do
      local d = dests[_index_0]
      if d.x == 6 and d.y == 6 then
        _accum_0[_len_0] = d
        _len_0 = _len_0 + 1
      end
    end
    atteint = _accum_0
  end
  helpers.assertTrue(#atteint > 0, "le relais permet d'atteindre (6,6)")
  local apres = j:captures_apres({
    4,
    4
  }, {
    6,
    6
  }, {
    pos(5, 5)
  }, {
    5,
    5
  })
  helpers.assertEqual(#apres, 1, "une capture apres le mouvement")
  helpers.assertTrue(option(apres, 7, 7), "la victime apres est le rond de (7,7)")
  local c = coup({
    4,
    4
  }, {
    6,
    6
  }, {
    victimes_avant = {
      pos(5, 5)
    },
    relais = {
      5,
      5
    },
    victimes = {
      pos(7, 7)
    }
  })
  helpers.assertTrue(j:coup_legal(c), "coup etendu complet legal")
  local h1, h2 = j:hachage()
  local etat = j:exporter()
  j:jouer(c)
  helpers.assertFalse(j:piece(5, 5), "victime AVANT retiree")
  helpers.assertFalse(j:piece(7, 7), "victime APRES retiree")
  helpers.assertFalse(j:piece(4, 4), "la case de depart est vide")
  helpers.assertEqual(j:piece(6, 6).valeur, 5, "la piece est arrivee en (6,6)")
  helpers.assertEqual(j:piece(6, 6).forme, "rond", "la piece n'a pas change de forme")
  helpers.assertEqual(#j.reserve[B], 2, "les deux victimes rejoignent la reserve du capteur")
  j:annuler()
  local h1b, h2b = j:hachage()
  helpers.assertEqual(h1, h1b, "hachage h1 identique apres annulation")
  helpers.assertEqual(h2, h2b, "hachage h2 identique apres annulation")
  helpers.assertEqual(j:exporter(), etat, "etat identique apres annulation")
  return helpers.assertEqual(j.trait, B, "le trait est revenu au joueur")
end))
push(helpers.runTest("§2.12 : capture avant illegale refusee", function()
  local j = partie(B)
  j:placer("rond", B, 5, 4, 4)
  j:placer("rond", N, 5, 5, 5)
  j:placer("rond", N, 7, 7, 7)
  helpers.assertEqual(#(j:captures_avant({
    4,
    4
  })), 1, "une seule victime avant")
  helpers.assertFalse(j:coup_legal(coup({
    4,
    4
  }, {
    6,
    6
  }, {
    victimes_avant = {
      pos(7, 7)
    },
    relais = {
      7,
      7
    }
  })), "victime avant non menacable refusee")
  helpers.assertFalse(j:coup_legal(coup({
    4,
    4
  }, {
    6,
    6
  }, {
    victimes_avant = {
      pos(5, 5)
    },
    relais = {
      6,
      4
    }
  })), "relais hors des victimes refuse")
  helpers.assertFalse(j:coup_legal(coup({
    4,
    4
  }, {
    5,
    5
  }, {
    victimes_avant = {
      pos(5, 5)
    }
  })), "victimes avant sans relais refusees")
  return helpers.assertTrue(j:coup_legal(coup({
    4,
    4
  }, {
    6,
    6
  }, {
    victimes_avant = {
      pos(5, 5)
    },
    relais = {
      5,
      5
    }
  })))
end))
push(helpers.runTest("§2.12 : mouvement irregulier apres capture avant refuse", function()
  local j = partie(B)
  j:placer("triangle", B, 9, 4, 4)
  j:placer("rond", N, 9, 4, 6)
  helpers.assertTrue(option((j:captures_avant({
    4,
    4
  })), 4, 6), "rencontre depuis la case actuelle")
  local irr = false
  local _list_0 = j:destinations({
    4,
    4
  })
  for _index_0 = 1, #_list_0 do
    local d = _list_0[_index_0]
    if d.x == 5 and d.y == 6 and not d.regulier then
      irr = true
    end
  end
  helpers.assertTrue(irr, "le cavalier (5,6) est une destination irreguliere")
  helpers.assertTrue(j:coup_legal(coup({
    4,
    4
  }, {
    5,
    6
  })), "l'irregulier sans capture est legal")
  helpers.assertEqual(#(j:captures_apres({
    4,
    4
  }, {
    5,
    6
  })), 0, "un irregulier ne capture jamais")
  helpers.assertFalse(j:coup_legal(coup({
    4,
    4
  }, {
    5,
    8
  }, {
    victimes_avant = {
      pos(4, 6)
    },
    relais = {
      4,
      6
    }
  })), "irregulier (cavalier) depuis le relais refuse")
  return helpers.assertTrue(j:coup_legal(coup({
    4,
    4
  }, {
    4,
    8
  }, {
    victimes_avant = {
      pos(4, 6)
    },
    relais = {
      4,
      6
    }
  })), "regulier depuis le relais accepte")
end))
push(helpers.runTest("journal : codage/decodage d'un coup avec victimes_avant et relais", function()
  local j = partie(B)
  j:placer("rond", B, 5, 4, 4)
  j:placer("rond", N, 5, 5, 5)
  j:placer("rond", N, 5, 7, 7)
  local c = coup({
    4,
    4
  }, {
    6,
    6
  }, {
    victimes_avant = {
      pos(5, 5)
    },
    relais = {
      5,
      5
    },
    victimes = {
      pos(7, 7)
    }
  })
  local s = Moteur.codage_coup(c)
  helpers.assertEqual(s, "e4xd5>d5c6xb7", "codage du coup etendu")
  local d = Moteur.decodage_coup(s)
  helpers.assertTrue(d, "decodage reussi")
  helpers.assertEqual(d.type, "mouvement")
  helpers.assertEqual(tostring(d.depart[1]) .. "," .. tostring(d.depart[2]), "4,4", "depart")
  helpers.assertEqual(tostring(d.arrivee[1]) .. "," .. tostring(d.arrivee[2]), "6,6", "arrivee")
  helpers.assertEqual(tostring(d.relais[1]) .. "," .. tostring(d.relais[2]), "5,5", "relais")
  helpers.assertEqual(#d.victimes_avant, 1, "une victime avant")
  helpers.assertEqual(tostring(d.victimes_avant[1].pos[1]) .. "," .. tostring(d.victimes_avant[1].pos[2]), "5,5")
  helpers.assertEqual(d.victimes_avant[1].etage, nil, "victime avant en bloc")
  helpers.assertEqual(#d.victimes, 1, "une victime apres")
  helpers.assertEqual(tostring(d.victimes[1].pos[1]) .. "," .. tostring(d.victimes[1].pos[2]), "7,7")
  helpers.assertTrue(j:coup_legal(d), "le coup decode est directement jouable")
  local s2 = Moteur.codage_coup(coup({
    4,
    4
  }, {
    5,
    5
  }, {
    victimes = {
      pos(6, 6, 2)
    }
  }))
  helpers.assertTrue(s2:find(":2", 1, true), "un etage porte :2 (" .. tostring(s2) .. ")")
  helpers.assertEqual(Moteur.decodage_coup(s2).victimes[1].etage, 2, "etage decode")
  local s3 = Moteur.codage_coup(coup({
    4,
    4
  }, {
    5,
    5
  }))
  helpers.assertEqual(s3, "e4d5", "mouvement simple : codage inchange")
  local d3 = Moteur.decodage_coup(s3)
  helpers.assertEqual(#d3.victimes_avant, 0, "aucune victime avant")
  helpers.assertEqual(d3.relais, nil, "aucun relais")
  return helpers.assertEqual(Moteur.codage_coup(Moteur.decodage_coup("e4d5")), Moteur.codage_coup(Moteur.decodage_coup(s3)), "decodage deterministe")
end))
push(helpers.runTest("sans_verification : capture et destination arbitraires", function()
  local j = partie(B)
  j:placer("rond", B, 5, 4, 4)
  j:placer("rond", N, 3, 1, 1)
  helpers.assertEqual(#(j:captures_avant({
    4,
    4
  })), 0, "aucune capture avant par defaut")
  helpers.assertFalse(j:coup_legal(coup({
    4,
    4
  }, {
    8,
    16
  }, {
    victimes = {
      pos(1, 1)
    }
  })), "capture arbitraire refusee par defaut")
  helpers.assertFalse(j:coup_legal(coup({
    4,
    4
  }, {
    8,
    16
  })), "destination arbitraire refusee par defaut")
  j.sans_verification = true
  local avant = j:captures_avant({
    4,
    4
  })
  helpers.assertEqual(#avant, 1, "toutes les pieces adverses sont capturables")
  helpers.assertTrue(option(avant, 1, 1), "la piece lointaine est proposee")
  helpers.assertEqual(#(j:destinations({
    4,
    4
  })), 8 * 16 - 2, "toutes les cases libres sont proposees")
  helpers.assertTrue(j:coup_legal(coup({
    4,
    4
  }, {
    8,
    16
  }, {
    victimes = {
      pos(1, 1)
    }
  })), "capture arbitraire acceptee")
  helpers.assertTrue(j:coup_legal(coup({
    4,
    4
  }, {
    2,
    15
  })), "destination arbitraire acceptee")
  helpers.assertFalse(j:coup_legal(coup({
    4,
    4
  }, {
    4,
    4
  })), "arrivee occupee refusee")
  helpers.assertFalse(j:coup_legal(coup({
    4,
    4
  }, {
    9,
    3
  })), "case hors plateau refusee")
  helpers.assertFalse(j:coup_legal(coup({
    8,
    16
  }, {
    2,
    15
  })), "depart vide refuse")
  local j2 = Moteur.importer(j:exporter())
  helpers.assertTrue(j2.sans_verification, "sans_verification conserve")
  local h1, h2 = j:hachage()
  local h1b, h2b = j2:hachage()
  helpers.assertEqual(h1, h1b, "hachage h1 identique apres relecture")
  return helpers.assertEqual(h2, h2b, "hachage h2 identique apres relecture")
end))
if not helpers.report(results) then
  os.exit(1)
end
return print("All tests passed")
