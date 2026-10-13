local concat
concat = table.concat
local helpers = require("test.helpers")
local Analyse = require("bg_analyse")
local results = { }
local push
push = function(v)
  results[#results + 1] = v
end
local E
E = function(wp, second, meilleur)
  return {
    wp = wp,
    second_wp = second,
    meilleur = meilleur,
    terminale = false
  }
end
local presque
presque = function(a, b, msg)
  if a == b then
    return true
  end
  if not (math.abs(a - b) < 1e-4) then
    error(msg or "attendu ~" .. tostring(b) .. ", obtenu " .. tostring(a))
  end
  return true
end
local alternatif
alternatif = function(k)
  if k % 2 == 0 then
    return 1
  else
    return 2
  end
end
push(helpers.runTest("wp_depuis_cp : 0 -> 0,5 ; grand cp -> proche de 1", function()
  helpers.assertEqual(Analyse.wp_depuis_cp(0), 0.5, "cp nul")
  presque(Analyse.wp_depuis_cp(1000), 0.9754474363)
  presque(Analyse.wp_depuis_cp(-1000), 0.0245525637)
  presque(Analyse.wp_depuis_cp(300), 0.7511255009)
  presque(Analyse.wp_depuis_cp(-300), 0.2488744991)
  presque(Analyse.wp_depuis_cp(-1000) + Analyse.wp_depuis_cp(1000), 1, "symétrie")
  helpers.assertTrue(Analyse.wp_depuis_cp(100) < Analyse.wp_depuis_cp(200), "croissant")
  helpers.assertEqual(Analyse.wp_depuis_cp(math.huge), 1, "mat vu comme +inf")
  return helpers.assertEqual(Analyse.wp_depuis_cp(-math.huge), 0)
end))
push(helpers.runTest("wp_depuis_score : logistique centrée sur l'échelle", function()
  helpers.assertEqual(Analyse.wp_depuis_score(0, 100), 0.5)
  presque(Analyse.wp_depuis_score(100, 100), 0.7310585786)
  presque(Analyse.wp_depuis_score(-100, 100), 0.2689414214)
  presque(Analyse.wp_depuis_score(300, 100), 0.9525741268)
  return helpers.assertTrue(Analyse.wp_depuis_score(200, 100) > 0.88)
end))
push(helpers.runTest("SEUILS : les seuils du plan, dans l'ordre", function()
  local s = Analyse.SEUILS
  helpers.assertEqual(s.excellent, 0.02)
  helpers.assertEqual(s.bon, 0.05)
  helpers.assertEqual(s.imprecision, 0.10)
  helpers.assertEqual(s.erreur, 0.20)
  return helpers.assertEqual(s.grand_ecart, 0.15)
end))
push(helpers.runTest("classer : partie vide (0 coup)", function()
  local anns = Analyse.classer({
    E(0.5)
  }, { }, { })
  helpers.assertEqual(type(anns), "table")
  return helpers.assertEqual(#anns, 0)
end))
push(helpers.runTest("classer : partie à un coup ; coup de mat (perte 0)", function()
  local evals = {
    E(0.6, nil, "e2e4"),
    E(0)
  }
  local anns = Analyse.classer(evals, {
    "e2e4"
  })
  helpers.assertEqual(#anns, 1)
  helpers.assertEqual(anns[1].k, 0)
  helpers.assertEqual(anns[1].coup, "e2e4")
  helpers.assertEqual(anns[1].meilleur, "e2e4")
  helpers.assertEqual(anns[1].wp_avant, 0.6)
  helpers.assertEqual(anns[1].wp_apres, 0)
  helpers.assertEqual(anns[1].perte, 0, "un coup qui donne mat ne perd rien")
  return helpers.assertEqual(anns[1].classe, "meilleur")
end))
push(helpers.runTest("classer : chaque seuil de perte à ses bornes", function()
  local cas = {
    {
      "0,019 -> excellent",
      0.5,
      0.519,
      "excellent"
    },
    {
      "0,02  -> bon",
      0.5,
      0.52,
      "bon"
    },
    {
      "0,049 -> bon",
      0.5,
      0.549,
      "bon"
    },
    {
      "0,05  -> imprécision",
      0.5,
      0.55,
      "imprecision"
    },
    {
      "0,099 -> imprécision",
      0.5,
      0.599,
      "imprecision"
    },
    {
      "0,10  -> erreur",
      0.5,
      0.6,
      "erreur"
    },
    {
      "0,199 -> erreur",
      0.5,
      0.699,
      "erreur"
    },
    {
      "0,20  -> gaffe",
      0.4,
      0.8,
      "gaffe"
    },
    {
      "0,60  -> gaffe",
      0.4,
      1.0,
      "gaffe"
    }
  }
  for _, c in ipairs(cas) do
    local evals = {
      E(c[2], nil, "autre"),
      E(c[3])
    }
    local anns = Analyse.classer(evals, {
      "moncoup"
    })
    helpers.assertEqual(anns[1].classe, c[4], c[1])
    helpers.assertEqual(anns[1].coup, "moncoup")
    helpers.assertEqual(anns[1].meilleur, "autre")
    if c[1]:match("^0,019") then
      presque(anns[1].perte, 0.019)
    end
  end
end))
push(helpers.runTest("classer : perte nulle ou négative bornée à 0", function()
  local evals = {
    E(0.3, nil, "autre"),
    E(0.2)
  }
  local anns = Analyse.classer(evals, {
    "moncoup"
  })
  helpers.assertEqual(anns[1].perte, 0)
  return helpers.assertEqual(anns[1].classe, "excellent")
end))
push(helpers.runTest("classer : meilleur coup / grand coup", function()
  local anns = Analyse.classer({
    E(0.8, nil, "g1f3"),
    E(0.8)
  }, {
    "g1f3"
  })
  helpers.assertEqual(anns[1].classe, "meilleur")
  helpers.assertEqual(anns[1].meilleur, "g1f3")
  presque(anns[1].perte, 0.6)
  anns = Analyse.classer({
    E(0.75, 0.60, "g1f3"),
    E(0.75)
  }, {
    "g1f3"
  })
  helpers.assertEqual(anns[1].classe, "grand_coup")
  anns = Analyse.classer({
    E(0.75, 0.65, "g1f3"),
    E(0.75)
  }, {
    "g1f3"
  })
  helpers.assertEqual(anns[1].classe, "meilleur")
  anns = Analyse.classer({
    E(0.75, 0.65, "b1c3"),
    E(0.25)
  }, {
    "g1f3"
  })
  return helpers.assertEqual(anns[1].classe, "excellent")
end))
push(helpers.runTest("classer : occasion manquée, cas positif", function()
  local evals = {
    E(0.7, nil, "autre"),
    E(0.9, 0.3, "autre"),
    E(0.3, nil, "autre"),
    E(0.3)
  }
  local anns = Analyse.classer(evals, {
    "c0",
    "c1"
  })
  helpers.assertEqual(anns[1].classe, "gaffe", "coup 0")
  return helpers.assertEqual(anns[2].classe, "occasion_manquee", "coup 1")
end))
push(helpers.runTest("classer : occasion manquée, cas négatifs", function()
  local evals = {
    E(0.2, nil, "autre"),
    E(0.8, nil, "autre"),
    E(0.35, nil, "autre"),
    E(0.35)
  }
  local anns = Analyse.classer(evals, {
    "c0",
    "c1"
  })
  helpers.assertEqual(anns[1].classe, "excellent", "coup 0 : excellent")
  helpers.assertEqual(anns[2].classe, "erreur", "pas d'occasion manquée")
  evals = {
    E(0.51, nil, "autre"),
    E(0.7, nil, "autre"),
    E(0.7, nil, "autre"),
    E(0.4)
  }
  anns = Analyse.classer(evals, {
    "c0",
    "c1"
  })
  helpers.assertEqual(anns[1].classe, "gaffe", "coup 0 : gaffe")
  helpers.assertEqual(anns[2].classe, "gaffe", "position pas assez bonne")
  evals = {
    E(0.7, nil, "autre"),
    E(0.9, 0.3, "autre"),
    E(0.19, nil, "autre"),
    E(0.19)
  }
  anns = Analyse.classer(evals, {
    "c0",
    "c1"
  })
  helpers.assertEqual(anns[2].classe, "imprecision", "perte trop faible")
  anns = Analyse.classer({
    E(0.9, nil, "autre"),
    E(0.21)
  }, {
    "c0"
  })
  return helpers.assertEqual(anns[1].classe, "erreur", "pas de coup précédent")
end))
push(helpers.runTest("classer : deux fautes de suite restent deux fautes", function()
  local evals = {
    E(0.7, nil, "autre"),
    E(0.9, 0.3, "autre"),
    E(0.3, nil, "autre"),
    E(0.21)
  }
  local anns = Analyse.classer(evals, {
    "c0",
    "c1",
    "c2"
  })
  helpers.assertEqual(anns[1].classe, "gaffe")
  helpers.assertEqual(anns[2].classe, "occasion_manquee")
  return helpers.assertEqual(anns[3].classe, "excellent")
end))
push(helpers.runTest("classer : brillant (positif)", function()
  local mat
  mat = function(k, j)
    return 39 - 3 * math.floor(k / 2)
  end
  local evals = {
    E(0.5, nil, "autre"),
    E(0.5),
    E(0.6)
  }
  local anns = Analyse.classer(evals, {
    "c0",
    "c1"
  }, {
    materiel = mat,
    trait = alternatif
  })
  helpers.assertEqual(anns[1].perte, 0)
  helpers.assertEqual(anns[1].classe, "brillant")
  return helpers.assertEqual(anns[2].classe, "erreur", "k+2 hors partie : jamais brillant")
end))
push(helpers.runTest("classer : brillant (négatifs)", function()
  local mat
  mat = function(k, j)
    return 39 - 3 * math.floor(k / 2)
  end
  local evals = {
    E(0.5, nil, "autre"),
    E(0.5),
    E(0.6)
  }
  local mat1
  mat1 = function(k, j)
    return 39 - math.floor(k / 2)
  end
  local anns = Analyse.classer(evals, {
    "c0",
    "c1"
  }, {
    materiel = mat1,
    trait = alternatif
  })
  helpers.assertEqual(anns[1].classe, "excellent", "sacrifice insuffisant")
  evals = {
    E(0.95, nil, "autre"),
    E(0.05),
    E(0.6)
  }
  anns = Analyse.classer(evals, {
    "c0",
    "c1"
  }, {
    materiel = mat,
    trait = alternatif
  })
  helpers.assertEqual(anns[1].classe, "excellent", "position déjà gagnée")
  evals = {
    E(0.4, nil, "autre"),
    E(0.6),
    E(0.6)
  }
  anns = Analyse.classer(evals, {
    "c0",
    "c1"
  }, {
    materiel = mat,
    trait = alternatif
  })
  helpers.assertEqual(anns[1].classe, "excellent", "coup trop mauvais")
  evals = {
    E(0.5, nil, "autre"),
    E(0.5),
    E(0.6)
  }
  anns = Analyse.classer(evals, {
    "c0",
    "c1"
  })
  return helpers.assertEqual(anns[1].classe, "excellent", "pas de matériel")
end))
push(helpers.runTest("classer : le comptage matériel suit le joueur au trait", function()
  local vus = { }
  local mat
  mat = function(k, j)
    vus[#vus + 1] = j
    return 39 - 3 * math.floor(k / 2)
  end
  local evals = {
    E(0.5, nil, "autre"),
    E(0.5),
    E(0.45),
    E(0.6)
  }
  local anns = Analyse.classer(evals, {
    "c0",
    "c1",
    "c2"
  }, {
    materiel = mat,
    trait = alternatif
  })
  helpers.assertEqual(anns[1].classe, "brillant", "coup 0 (joueur 1)")
  helpers.assertEqual(anns[2].classe, "brillant", "coup 1 (joueur 2)")
  helpers.assertEqual(concat(vus, ","), "1,1,2,2", "deux demi-coups par coup")
  vus = { }
  local mat2
  mat2 = function(k, j)
    vus[#vus + 1] = j
    return 39 - 3 * math.floor(k / 2)
  end
  Analyse.classer(evals, {
    "c0",
    "c1",
    "c2"
  }, {
    materiel = mat2
  })
  return helpers.assertEqual(concat(vus, ","), "1,1,2,2", "alternance par défaut")
end))
push(helpers.runTest("domination : point de vue joueur 1, trait alterné", function()
  local d = Analyse.domination({
    E(0.5),
    E(0.8),
    E(0.25)
  }, alternatif)
  helpers.assertEqual(#d, 3)
  helpers.assertEqual(d[1], 0, "0,5 en position 0 (joueur 1 au trait)")
  presque(d[2], -0.6, "joueur 2 au trait : 1 - 2*0,8")
  presque(d[3], -0.5, "joueur 1 au trait : 2*0,25 - 1")
  for _index_0 = 1, #d do
    local v = d[_index_0]
    helpers.assertTrue(v >= -1 and v <= 1, "valeur bornée dans [-1,1]")
  end
end))
push(helpers.runTest("domination : passage (même joueur deux fois de suite)", function()
  local trait
  trait = function(k)
    return 1
  end
  local d = Analyse.domination({
    E(0.5),
    E(0.9),
    E(0.9)
  }, trait)
  helpers.assertEqual(d[1], 0)
  presque(d[2], 0.8)
  return presque(d[3], 0.8, "aucun décalage de camp sur un passage")
end))
push(helpers.runTest("domination : partie vide et camps successifs", function()
  local d = Analyse.domination({
    E(0.75)
  }, alternatif)
  helpers.assertEqual(#d, 1)
  presque(d[1], 0.5)
  d = Analyse.domination({
    E(1),
    E(0),
    E(1)
  }, alternatif)
  presque(d[1], 1, "blancs gagnants")
  presque(d[2], 1, "noirs au trait perdus")
  presque(d[3], 1)
  d = Analyse.domination({
    E(0),
    E(1)
  }, function(k)
    if k == 1 then
      return 1
    else
      return 1
    end
  end)
  presque(d[1], -1, "blancs perdants")
  return presque(d[2], 1, "noirs gagnants")
end))
push(helpers.runTest("critiques : classes retenues, dans l'ordre des coups", function()
  local evals = {
    E(0.7, nil, "autre"),
    E(0.9, 0.3, "autre"),
    E(0.3, 0.10, "c2"),
    E(0.3, nil, "autre"),
    E(0.85, nil, "autre"),
    E(0.1, nil, "autre"),
    E(0.94)
  }
  local coups = {
    "c0",
    "c1",
    "c2",
    "c3",
    "c4",
    "c5"
  }
  local anns = Analyse.classer(evals, coups)
  local classes
  do
    local _accum_0 = { }
    local _len_0 = 1
    for _index_0 = 1, #anns do
      local a = anns[_index_0]
      _accum_0[_len_0] = a.classe
      _len_0 = _len_0 + 1
    end
    classes = _accum_0
  end
  helpers.assertEqual(concat(classes, ","), "gaffe,occasion_manquee,grand_coup,erreur,excellent,bon")
  local crit = Analyse.critiques(anns)
  helpers.assertEqual(concat((function()
    local _accum_0 = { }
    local _len_0 = 1
    for _index_0 = 1, #crit do
      local a = crit[_index_0]
      _accum_0[_len_0] = a.classe
      _len_0 = _len_0 + 1
    end
    return _accum_0
  end)(), ","), "gaffe,occasion_manquee,grand_coup,erreur")
  helpers.assertEqual(concat((function()
    local _accum_0 = { }
    local _len_0 = 1
    for _index_0 = 1, #crit do
      local a = crit[_index_0]
      _accum_0[_len_0] = a.k
      _len_0 = _len_0 + 1
    end
    return _accum_0
  end)(), ","), "0,1,2,3")
  return helpers.assertEqual(#Analyse.critiques({ }), 0)
end))
push(helpers.runTest("sérialisation : aller-retour", function()
  local evals = {
    E(0.7, nil, "autre"),
    E(0.6, nil, "g1f3"),
    E(0.75, 0.60, "b1c3"),
    E(0.6),
    E(0.6)
  }
  local anns = Analyse.classer(evals, {
    "c0",
    "c1",
    "c2"
  })
  local dom = Analyse.domination(evals, alternatif)
  local texte = Analyse.serialiser({
    annotations = anns,
    domination = dom
  })
  local relu = Analyse.parser(texte)
  helpers.assertEqual(type(relu), "table", "texte relu")
  helpers.assertEqual(#relu.annotations, #anns)
  helpers.assertEqual(#relu.domination, #dom)
  for i, a in ipairs(anns) do
    local b = relu.annotations[i]
    helpers.assertEqual(b.k, a.k, "k " .. tostring(i))
    helpers.assertEqual(b.classe, a.classe, "classe " .. tostring(i))
    helpers.assertEqual(b.coup, a.coup, "coup " .. tostring(i))
    helpers.assertEqual(b.meilleur, a.meilleur, "meilleur " .. tostring(i))
    presque(b.perte, a.perte, "perte " .. tostring(i))
    presque(b.wp_avant, a.wp_avant, "wp avant " .. tostring(i))
    presque(b.wp_apres, a.wp_apres, "wp après " .. tostring(i))
  end
  for i, v in ipairs(dom) do
    presque(relu.domination[i], v, "domination " .. tostring(i))
  end
end))
push(helpers.runTest("sérialisation : meilleur absent, coup à espaces", function()
  local anns = Analyse.classer({
    E(0.5),
    E(0.5)
  }, {
    "b4 d6 f8"
  })
  local texte = Analyse.serialiser({
    annotations = anns
  })
  local relu = Analyse.parser(texte)
  helpers.assertEqual(#relu.annotations, 1)
  helpers.assertEqual(relu.annotations[1].coup, "b4 d6 f8")
  helpers.assertEqual(relu.annotations[1].meilleur, nil, "meilleur absent")
  helpers.assertEqual(relu.annotations[1].classe, "excellent")
  helpers.assertEqual(#relu.domination, 0, "pas de domination sérialisée")
  local vide = Analyse.parser(Analyse.serialiser({
    annotations = { }
  }))
  return helpers.assertEqual(#vide.annotations, 0)
end))
push(helpers.runTest("parser : un texte étranger ou cassé vaut nil", function()
  helpers.assertEqual(Analyse.parser(""), nil, "texte vide")
  helpers.assertEqual(Analyse.parser("n'importe quoi"), nil)
  helpers.assertEqual(Analyse.parser(nil), nil)
  local texte = Analyse.serialiser({
    annotations = { },
    domination = {
      0.5
    }
  })
  helpers.assertEqual(Analyse.parser(texte:sub(1, 4)), nil, "en-tête coupé")
  local casse = texte .. "\ncoup 0|inconnu|0,5|0,5|0,5|c0|c0"
  helpers.assertEqual(Analyse.parser(casse), nil, "ligne de coup mal formée")
  return helpers.assertEqual(Analyse.parser(texte .. "\ncourbe 0,5"), nil, "ligne inconnue")
end))
if not helpers.report(results) then
  os.exit(1)
end
return print("All tests passed")
