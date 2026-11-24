local helpers = require("test.helpers")
local concat
concat = table.concat
local Sgf = require("bg_sgf")
local results = { }
local push
push = function(v)
  results[#results + 1] = v
end
local contient
contient = function(s, motif)
  return string.find(s, motif, 1, true) ~= nil
end
local partie
partie = function(coups, extra)
  if extra == nil then
    extra = { }
  end
  local t = {
    coups = coups,
    taille = 9
  }
  for k, v in pairs(extra) do
    t[k] = v
  end
  return t
end
push(helpers.runTest("conversion : 9x9 (cas de reference)", function()
  helpers.assertEqual("ee", Sgf.vers_sgf("e5", 9), "centre e5 -> ee")
  helpers.assertEqual("aa", Sgf.vers_sgf("a9", 9), "coin haut-gauche a9 -> aa")
  helpers.assertEqual("ii", Sgf.vers_sgf("j1", 9), "coin bas-droit j1 -> ii")
  helpers.assertEqual("e5", Sgf.depuis_sgf("ee", 9), "ee -> e5")
  helpers.assertEqual("a9", Sgf.depuis_sgf("aa", 9), "aa -> a9")
  return helpers.assertEqual("j1", Sgf.depuis_sgf("ii", 9), "ii -> j1")
end))
push(helpers.runTest("conversion : la colonne apres 'h' saute la lettre 'i'", function()
  helpers.assertEqual("is", Sgf.vers_sgf("j1", 19), "j1 (19) -> is")
  helpers.assertEqual("sa", Sgf.vers_sgf("t19", 19), "t19 (19) -> sa (haut-droit)")
  helpers.assertEqual("aa", Sgf.vers_sgf("a19", 19), "a19 (19) -> aa")
  helpers.assertEqual("ss", Sgf.vers_sgf("t1", 19), "t1 (19) -> ss (bas-droit)")
  helpers.assertEqual("t19", Sgf.depuis_sgf("sa", 19), "sa -> t19")
  helpers.assertEqual("t1", Sgf.depuis_sgf("ss", 19), "ss -> t1")
  helpers.assertEqual("j11", Sgf.depuis_sgf("ii", 19), "ii (19) -> j11")
  helpers.assertEqual("k10", Sgf.depuis_sgf("jj", 19), "colonne SGF 10 -> notre k")
  return helpers.assertEqual("j1", Sgf.depuis_sgf("ii", 9), "ii (9) -> j1 : notre lettre « i » n existe pas")
end))
push(helpers.runTest("conversion : 13x13", function()
  helpers.assertEqual("eg", Sgf.vers_sgf("e7", 13), "centre e7 -> eg")
  helpers.assertEqual("aa", Sgf.vers_sgf("a13", 13), "coin haut-gauche")
  helpers.assertEqual("lm", Sgf.vers_sgf("m1", 13), "coin bas-droit")
  helpers.assertEqual("m1", Sgf.depuis_sgf("lm", 13), "lm -> m1")
  helpers.assertEqual("a13", Sgf.depuis_sgf("aa", 13), "aa -> a13")
  return helpers.assertEqual("e7", Sgf.depuis_sgf("eg", 13), "eg -> e7")
end))
push(helpers.runTest("conversion : aller-retour sur toute la surface 9x9", function()
  for r = 1, 9 do
    for c = 1, 9 do
      local nom = Sgf.nom_case(c, r, 9)
      local sgf = Sgf.vers_sgf(nom, 9)
      helpers.assertTrue(sgf, tostring(nom) .. " exportable")
      helpers.assertEqual(nom, Sgf.depuis_sgf(sgf, 9), "aller-retour " .. tostring(nom) .. " -> " .. tostring(sgf))
    end
  end
end))
push(helpers.runTest("conversion : une passe", function()
  helpers.assertEqual("", Sgf.vers_sgf("pass", 9), "pass -> valeur vide")
  helpers.assertEqual("pass", Sgf.depuis_sgf("", 9), "valeur vide -> pass")
  helpers.assertEqual("pass", Sgf.depuis_sgf("tt", 19), "tt -> pass sur 19")
  return helpers.assertEqual("pass", Sgf.depuis_sgf("tt", 9), "tt vaut aussi une passe sur 9")
end))
push(helpers.runTest("conversion : noms et coordonnees invalides", function()
  helpers.assertEqual(nil, Sgf.vers_sgf("z9", 9), "colonne inexistante")
  helpers.assertEqual(nil, Sgf.vers_sgf("i5", 9), "la lettre « i » n'existe pas chez nous")
  helpers.assertEqual(nil, Sgf.vers_sgf("e0", 9), "rangee nulle")
  helpers.assertEqual(nil, Sgf.vers_sgf("k9", 9), "colonne 10 (« k ») hors goban 9")
  helpers.assertEqual(nil, Sgf.depuis_sgf("zz", 9), "coordonnee hors goban")
  return helpers.assertEqual(nil, Sgf.depuis_sgf("d", 9), "coordonnee trop courte")
end))
push(helpers.runTest("export : partie courte, en-tetes et resultat", function()
  local p = {
    coups = {
      "d4",
      "pass"
    },
    taille = 9,
    komi = 7.5,
    resultat = "1-0",
    noir = "Humain",
    blanc = "Machine (niveau 5)"
  }
  local texte, err = Sgf.exporter(p)
  helpers.assertTrue(texte, "export valide (" .. tostring(err) .. ")")
  return helpers.assertEqual("(;GM[1]FF[4]CA[UTF-8]SZ[9]KM[7.5]RU[Chinese]PB[Humain]" .. "PW[Machine (niveau 5)]RE[B+];B[df];W[])", texte, "texte SGF exact")
end))
push(helpers.runTest("export : les noirs jouent en premier, la passe est vide", function()
  local texte = Sgf.exporter(partie({
    "e5",
    "e4",
    "pass",
    "d5",
    "pass",
    "pass"
  }))
  return helpers.assertEqual("(;GM[1]FF[4]CA[UTF-8]SZ[9]RU[Chinese];B[ee];W[ef];B[];W[de];B[];W[])", texte, "alternance noir/blanc et passes vides")
end))
push(helpers.runTest("export : resultats", function()
  local cas = {
    "1-0",
    "B+",
    "0-1",
    "W+",
    "1/2-1/2",
    "0",
    "*",
    false,
    "",
    false
  }
  for i = 1, #cas, 2 do
    local resultat, attendu = cas[i], cas[i + 1]
    local texte = Sgf.exporter({
      coups = {
        "e5"
      },
      taille = 9,
      resultat = resultat
    })
    if attendu then
      helpers.assertTrue(contient(texte, "RE[" .. tostring(attendu) .. "]"), "RE pour " .. tostring(resultat) .. " (" .. tostring(texte) .. ")")
    else
      helpers.assertFalse(contient(texte, "RE["), "pas de RE pour " .. tostring(resultat) .. " (" .. tostring(texte) .. ")")
    end
  end
  local texte = Sgf.exporter(partie({
    "e5"
  }))
  return helpers.assertFalse(contient(texte, "RE["), "pas de RE sans resultat")
end))
push(helpers.runTest("export : komi entier ou absent", function()
  local texte = Sgf.exporter({
    coups = {
      "e5"
    },
    taille = 9,
    komi = 6
  })
  helpers.assertTrue(contient(texte, "KM[6]"), "KM[6] : entier sans decimale (" .. tostring(texte) .. ")")
  texte = Sgf.exporter(partie({
    "e5"
  }))
  return helpers.assertFalse(contient(texte, "KM["), "pas de KM sans komi")
end))
push(helpers.runTest("export : valeurs echappees", function()
  local texte = Sgf.exporter({
    coups = {
      "e5"
    },
    taille = 9,
    noir = "a]b",
    blanc = "c\\d"
  })
  helpers.assertTrue(contient(texte, "PB[a\\]b]"), "crochet echappe (" .. tostring(texte) .. ")")
  return helpers.assertTrue(contient(texte, "PW[c\\\\d]"), "antislash echappe (" .. tostring(texte) .. ")")
end))
push(helpers.runTest("export : erreurs lisibles", function()
  local texte, err = Sgf.exporter(nil)
  helpers.assertFalse(texte, "partie absente refusee")
  helpers.assertTrue(type(err) == "string" and #err > 0, "erreur textuelle")
  texte, err = Sgf.exporter({
    taille = 9,
    coups = {
      "z9"
    }
  })
  helpers.assertFalse(texte, "case invalide refusee")
  helpers.assertTrue(contient(err, "z9"), "case citee dans l'erreur (" .. tostring(err) .. ")")
  texte, err = Sgf.exporter({
    taille = 11,
    coups = { }
  })
  helpers.assertFalse(texte, "taille hors 9/13/19 refusee")
  return helpers.assertTrue(type(err) == "string" and #err > 0, "erreur textuelle (taille)")
end))
push(helpers.runTest("import : le texte exporte", function()
  local p = {
    coups = {
      "d4",
      "pass"
    },
    taille = 9,
    komi = 7.5,
    resultat = "1-0",
    noir = "Humain",
    blanc = "Machine (niveau 5)"
  }
  local texte = Sgf.exporter(p)
  local r, err = Sgf.importer(texte)
  helpers.assertTrue(r, "import valide (" .. tostring(err) .. ")")
  helpers.assertEqual("d4 pass", concat(r.coups, " "), "coups rendus")
  helpers.assertEqual(9, r.taille, "taille")
  helpers.assertEqual(7.5, r.komi, "komi")
  helpers.assertEqual("1-0", r.resultat, "resultat")
  helpers.assertEqual("Humain", r.noir, "noir")
  return helpers.assertEqual("Machine (niveau 5)", r.blanc, "blanc")
end))
push(helpers.runTest("import : tolerances de mise en forme", function()
  local r, err = Sgf.importer("( ; GM[1] FF[4]\n SZ[13] KM[6.5]\n ; B[EE]\n ; W[dd] ; B[] )")
  helpers.assertTrue(r, "import valide (" .. tostring(err) .. ")")
  helpers.assertEqual("e9 d10 pass", concat(r.coups, " "), "coups lus (" .. tostring(err) .. ")")
  helpers.assertEqual(13, r.taille, "taille 13")
  return helpers.assertEqual(6.5, r.komi, "komi 6.5")
end))
push(helpers.runTest("import : proprietes et commentaires ignores", function()
  local r, err = Sgf.importer("(;GM[1]FF[4]SZ[9]AN[Une \\] partie]C[debut]PB[A]PW[B]" .. ";C[un \\] ici]B[dd];B[ee]C[note];W[])")
  helpers.assertTrue(r, "import valide (" .. tostring(err) .. ")")
  helpers.assertEqual("d6 e5 pass", concat(r.coups, " "), "coups (" .. tostring(err) .. ")")
  return helpers.assertEqual("A", r.noir, "PB lu malgre le commentaire")
end))
push(helpers.runTest("import : variations -> ligne principale", function()
  local r, err = Sgf.importer("(;GM[1]SZ[9];B[dd](;W[cc];B[ee](;W[ff]))(;W[aa]);W[ee])")
  helpers.assertTrue(r, "import valide (" .. tostring(err) .. ")")
  return helpers.assertEqual("d6 e5", concat(r.coups, " "), "ligne principale seule (" .. tostring(err) .. ")")
end))
push(helpers.runTest("import : resultats lus", function()
  local cas = {
    "RE[B+]",
    "1-0",
    "RE[B+R]",
    "1-0",
    "RE[B+3.5]",
    "1-0",
    "RE[B+T]",
    "1-0",
    "RE[W+]",
    "0-1",
    "RE[W+R]",
    "0-1",
    "RE[W+Resign]",
    "0-1",
    "RE[W+3.5]",
    "0-1",
    "RE[0]",
    "1/2-1/2",
    "RE[Draw]",
    "1/2-1/2",
    "RE[Jigo]",
    "1/2-1/2",
    "RE[?]",
    "*",
    "RE[Void]",
    "*",
    "",
    "*"
  }
  for i = 1, #cas, 2 do
    local re, attendu = cas[i], cas[i + 1]
    local r, err = Sgf.importer("(;GM[1]SZ[9]" .. tostring(re) .. ";B[dd])")
    helpers.assertTrue(r, "import RE[" .. tostring(re) .. "] (" .. tostring(err) .. ")")
    helpers.assertEqual(attendu, r.resultat, "RE[" .. tostring(re) .. "] -> " .. tostring(attendu))
  end
end))
push(helpers.runTest("import : SZ absent -> 19, SZ invalide refuse", function()
  local r, err = Sgf.importer("(;GM[1];B[dd])")
  helpers.assertTrue(r, "import sans SZ (" .. tostring(err) .. ")")
  helpers.assertEqual(19, r.taille, "taille par defaut 19")
  local tailles = {
    "11",
    "5",
    "19:13",
    "0",
    "abc"
  }
  for _index_0 = 1, #tailles do
    local sz = tailles[_index_0]
    r, err = Sgf.importer("(;GM[1]SZ[" .. tostring(sz) .. "];B[dd])")
    helpers.assertFalse(r, "SZ[" .. tostring(sz) .. "] refuse")
    helpers.assertTrue(type(err) == "string" and #err > 0, "erreur textuelle pour SZ[" .. tostring(sz) .. "]")
  end
end))
push(helpers.runTest("import : handicap refuse", function()
  local props = {
    "AB[dd]",
    "AW[ee]",
    "AE[aa][bb]"
  }
  for _index_0 = 1, #props do
    local prop = props[_index_0]
    local r, err = Sgf.importer("(;GM[1]SZ[9]" .. tostring(prop) .. ";B[dd])")
    helpers.assertFalse(r, tostring(prop) .. " refuse")
    helpers.assertTrue(contient(err, "handicap"), "handicap cite pour " .. tostring(prop) .. " (" .. tostring(err) .. ")")
  end
  local r, err = Sgf.importer("(;GM[1]SZ[9]HA[3];B[dd])")
  helpers.assertFalse(r, "HA[3] refuse")
  helpers.assertTrue(contient(err, "handicap"), "handicap cite pour HA[3] (" .. tostring(err) .. ")")
  r, err = Sgf.importer("(;GM[1]SZ[9]HA[1];B[dd])")
  return helpers.assertTrue(r, "HA[1] accepte (partie sans pierres de handicap) (" .. tostring(err) .. ")")
end))
push(helpers.runTest("import : jeu autre que le go refuse", function()
  local r, err = Sgf.importer("(;GM[2]SZ[9];B[dd])")
  helpers.assertFalse(r, "GM[2] refuse")
  return helpers.assertTrue(type(err) == "string" and #err > 0, "erreur textuelle (" .. tostring(err) .. ")")
end))
push(helpers.runTest("import : coordonnee hors goban refusee", function()
  local r, err = Sgf.importer("(;GM[1]SZ[9];B[dd];W[zz])")
  helpers.assertFalse(r, "coordonnee hors goban refusee")
  helpers.assertTrue(type(err) == "string" and #err > 0, "erreur textuelle (" .. tostring(err) .. ")")
  r, err = Sgf.importer("(;GM[1]SZ[9];B[dd];W[jj])")
  return helpers.assertFalse(r, "colonne hors goban 9 refusee")
end))
push(helpers.runTest("import : texte vide ou illisible -> erreur, jamais d'exception", function()
  local textes = {
    "",
    "   ",
    "pas du sgf",
    "(;GM[1]SZ[9];B[dd)",
    "(;GM[1]SZ[9];B[dd]X[",
    "()"
  }
  for _index_0 = 1, #textes do
    local t = textes[_index_0]
    local r, err = Sgf.importer(t)
    helpers.assertFalse(r, "refuse : " .. tostring(t))
    helpers.assertTrue(type(err) == "string", "erreur textuelle : " .. tostring(t))
    helpers.assertTrue(#err > 0, "erreur non vide : " .. tostring(t))
  end
  local valeurs = {
    false,
    42
  }
  for _index_0 = 1, #valeurs do
    local valeur = valeurs[_index_0]
    local r, err = Sgf.importer(valeur)
    helpers.assertFalse(r, "refuse : " .. tostring(tostring(valeur)))
    helpers.assertTrue(type(err) == "string", "erreur textuelle : " .. tostring(tostring(valeur)))
  end
end))
push(helpers.runTest("import : deux coups de la meme couleur d'affilee acceptes", function()
  local r, err = Sgf.importer("(;GM[1]SZ[9];B[dd];B[ee];W[cc])")
  helpers.assertTrue(r, "la legitimite n'est pas verifiee ici (" .. tostring(err) .. ")")
  return helpers.assertEqual("d6 e5 c7", concat(r.coups, " "), "coups acceptes tels quels")
end))
push(helpers.runTest("aller-retour : KM[6.5] et RE[W+R]", function()
  local r, err = Sgf.importer("(;GM[1]FF[4]SZ[9]KM[6.5]RU[Chinese]RE[W+R];B[df];W[])")
  helpers.assertTrue(r, "import KM[6.5] RE[W+R] (" .. tostring(err) .. ")")
  helpers.assertEqual(6.5, r.komi, "KM[6.5] lu")
  helpers.assertEqual("0-1", r.resultat, "RE[W+R] = victoire des blancs")
  local texte = Sgf.exporter({
    coups = r.coups,
    taille = r.taille,
    komi = r.komi,
    resultat = r.resultat
  })
  helpers.assertTrue(contient(texte, "KM[6.5]"), "KM[6.5] reecrit tel quel (" .. tostring(texte) .. ")")
  return helpers.assertTrue(contient(texte, "RE[W+]"), "RE[W+R] reecrit en RE[W+] (" .. tostring(texte) .. ")")
end))
push(helpers.runTest("aller-retour : export puis import", function()
  local tailles = {
    9,
    13,
    19
  }
  for _index_0 = 1, #tailles do
    local taille = tailles[_index_0]
    local coups = { }
    for i = 1, 40 do
      coups[#coups + 1] = Sgf.nom_case(1 + (i * 5) % taille, 1 + (i * 3) % taille, taille)
    end
    coups[3], coups[4] = "pass", "pass"
    local p = {
      coups = coups,
      taille = taille,
      komi = 7.5,
      resultat = "1/2-1/2",
      noir = "Humain",
      blanc = "Machine"
    }
    local texte, err = Sgf.exporter(p)
    helpers.assertTrue(texte, "export " .. tostring(taille) .. " (" .. tostring(err) .. ")")
    local r
    r, err = Sgf.importer(texte)
    helpers.assertTrue(r, "import " .. tostring(taille) .. " (" .. tostring(err) .. ")\n" .. tostring(texte))
    helpers.assertEqual(concat(coups, " "), concat(r.coups, " "), "aller-retour " .. tostring(taille))
    helpers.assertEqual(taille, r.taille, "taille " .. tostring(taille))
    helpers.assertEqual(7.5, r.komi, "komi " .. tostring(taille))
    helpers.assertEqual("1/2-1/2", r.resultat, "resultat " .. tostring(taille))
    helpers.assertEqual("Humain", r.noir, "noir " .. tostring(taille))
    helpers.assertEqual("Machine", r.blanc, "blanc " .. tostring(taille))
  end
end))
if not helpers.report(results) then
  os.exit(1)
end
return print("All tests passed")
