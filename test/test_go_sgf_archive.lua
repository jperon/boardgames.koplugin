local helpers = require("test.helpers")
local faux = require("test.faux_koreader")
local results = { }
local push
push = function(v)
  results[#results + 1] = v
end
local BB = {
  COLOR_BLACK = 0x000000,
  COLOR_WHITE = 0xFFFFFF,
  new = function()
    local bb = { }
    bb.fill = function() end
    bb.getWidth = function()
      return 0
    end
    bb.getHeight = function()
      return 0
    end
    bb.setRotation = function() end
    bb.paintRect = function() end
    bb.paintCircle = function() end
    bb.free = function() end
    return bb
  end
}
package.loaded["ffi/blitbuffer"] = BB
package.loaded["ui/widget/iconwidget"] = faux.widget()
package.loaded["ui/widget/textboxwidget"].setText = function() end
local Reglages = require("bg_ouverture").Reglages
local store = { }
Reglages.data_dir = "./tests/tmp"
Reglages.new_settings = function(chemin)
  local _update_0 = chemin
  store[_update_0] = store[_update_0] or { }
  local d = store[chemin]
  return {
    readSetting = function(_, cle)
      return d[cle]
    end,
    saveSetting = function(_, cle, v)
      d[cle] = v
    end,
    flush = function()
      return true
    end,
    close = function()
      return true
    end
  }
end
os.execute("mkdir -p tests/tmp")
local Partie = require("bg_partie")
local Sgf = require("bg_sgf")
local jeu = require("bg_go")
local Go = require("board_games_go")
local def = Go.def
local suite
suite = function(taille, n)
  jeu:commencer(taille)
  local noms = { }
  for _ = 1, n do
    local trouve = false
    for essai = 1, taille do
      for y = 1, taille do
        if trouve then
          break
        end
        if jeu:verifier_coup(essai, y) then
          noms[#noms + 1] = jeu:nom_case(essai, y)
          jeu:placer(essai, y)
          trouve = true
        end
      end
    end
  end
  jeu:commencer(taille)
  return noms
end
local suite_avec_passage
suite_avec_passage = function(taille)
  jeu:commencer(taille)
  local noms = { }
  for _, case in ipairs({
    {
      2,
      2
    },
    {
      3,
      3
    },
    {
      2,
      3
    },
    {
      3,
      2
    }
  }) do
    noms[#noms + 1] = jeu:nom_case(case[1], case[2])
    jeu:placer(case[1], case[2])
  end
  noms[#noms + 1] = "pass"
  jeu:passer()
  for _, case in ipairs({
    {
      4,
      4
    },
    {
      5,
      5
    }
  }) do
    noms[#noms + 1] = jeu:nom_case(case[1], case[2])
    jeu:placer(case[1], case[2])
  end
  jeu:commencer(taille)
  return noms
end
push(helpers.runTest("go : formats_echange publie le SGF", function()
  local fmts = def.formats_echange()
  helpers.assertTrue(type(fmts) == "table", "liste de formats")
  helpers.assertEqual(#fmts, 1, "un seul format d'echange")
  helpers.assertEqual(fmts[1].id, "sgf", "identifiant du format")
  helpers.assertEqual(fmts[1].extension, "sgf", "extension du fichier")
  return helpers.assertTrue(type(fmts[1].libelle) == "string" and #fmts[1].libelle > 0, "libelle")
end))
push(helpers.runTest("go : format inconnu -> nil et message", function()
  jeu:commencer(9)
  local texte, err = def.convertir_export("fen", Partie.nouvelle({
    jeu = "go",
    coups = {
      "e5"
    }
  }))
  helpers.assertEqual(texte, nil, "export refuse")
  helpers.assertTrue(type(err) == "string" and #err > 0, "message d'export")
  local partie
  partie, err = def.convertir_import("fen", "(;GM[1]SZ[9];B[ee])")
  helpers.assertEqual(partie, nil, "import refuse")
  helpers.assertTrue(type(err) == "string" and #err > 0, "message d'import")
  return helpers.assertTrue(def.convertir_export("xxx", nil) == nil, "meme format inconnu")
end))
push(helpers.runTest("go : aller-retour SGF en 9x9 (coups et passage)", function()
  local noms = suite_avec_passage(9)
  jeu:rejouer(noms)
  local p = Partie.nouvelle({
    jeu = "go",
    coups = (function()
      local _accum_0 = { }
      local _len_0 = 1
      local _list_0 = jeu:coups()
      for _index_0 = 1, #_list_0 do
        local c = _list_0[_index_0]
        _accum_0[_len_0] = c
        _len_0 = _len_0 + 1
      end
      return _accum_0
    end)(),
    resultat = "*",
    blancs = "Humain",
    noirs = "Machine"
  })
  local texte, err = def.convertir_export("sgf", p)
  helpers.assertTrue(type(texte) == "string", "texte SGF produit")
  helpers.assertTrue(texte:find("SZ[9]", 1, true) ~= nil, "taille 9 dans l'en-tete")
  helpers.assertTrue(texte:find("B[]", 1, true) ~= nil, "le passage s'ecrit B[]")
  local q
  q, err = def.convertir_import("sgf", texte)
  helpers.assertTrue(q ~= nil, "import reussi (" .. tostring(tostring(err)) .. ")")
  helpers.assertEqual(q.jeu, "go")
  helpers.assertEqual(table.concat(q.coups, ","), table.concat(jeu:coups(), ","), "journal identique")
  helpers.assertEqual(q.config.taille, 9, "config.taille")
  helpers.assertEqual(q.blancs, "Humain", "PW reprend partie.blancs (camp blanc reel)")
  helpers.assertEqual(q.noirs, "Machine", "PB reprend partie.noirs")
  return helpers.assertEqual(q.resultat, "*", "partie non terminee -> « * »")
end))
push(helpers.runTest("go : aller-retour SGF en 13x13", function()
  local noms = suite(13, 6)
  local p = Partie.nouvelle({
    jeu = "go",
    coups = noms,
    resultat = "1-0",
    blancs = "Humain",
    noirs = "Humain"
  })
  local texte, err = def.convertir_export("sgf", p)
  helpers.assertTrue(type(texte) == "string", "texte SGF 13 (" .. tostring(tostring(err)) .. ")")
  helpers.assertTrue(texte:find("SZ[13]", 1, true) ~= nil, "taille 13")
  helpers.assertTrue(texte:find("RE[B+]", 1, true) ~= nil, "resultat 1-0 -> RE[B+]")
  local q = def.convertir_import("sgf", texte)
  helpers.assertTrue(q ~= nil)
  helpers.assertEqual(q.config.taille, 13, "config.taille = 13")
  helpers.assertEqual(table.concat(q.coups, ","), table.concat(noms, ","), "journal identique en 13x13")
  return helpers.assertEqual(q.resultat, "1-0", "resultat conserve")
end))
push(helpers.runTest("go : aller-retour SGF avec KM[6.5] et RE[W+R]", function()
  local noms = suite(9, 4)
  local p = Partie.nouvelle({
    jeu = "go",
    coups = noms,
    resultat = "0-1",
    noirs = "Humain",
    blancs = "Humain",
    config = {
      taille = 9,
      komi = 6.5
    }
  })
  local texte, err = def.convertir_export("sgf", p)
  helpers.assertTrue(type(texte) == "string", "export SGF (" .. tostring(tostring(err)) .. ")")
  helpers.assertTrue(texte:find("KM[6.5]", 1, true) ~= nil, "KM[6.5] ecrit (" .. tostring(texte) .. ")")
  helpers.assertTrue(texte:find("RE[W+]", 1, true) ~= nil, "resultat 0-1 -> RE[W+] (" .. tostring(texte) .. ")")
  local entree = texte:gsub("RE%[W%+]", "RE[W+R]")
  local q
  q, err = def.convertir_import("sgf", entree)
  helpers.assertTrue(q ~= nil, "import RE[W+R] reussi (" .. tostring(tostring(err)) .. ")")
  helpers.assertEqual(q.config.komi, 6.5, "KM[6.5] conserve dans la partie importee")
  helpers.assertEqual(q.resultat, "0-1", "RE[W+R] = victoire des blancs")
  local sortie = def.convertir_export("sgf", q)
  helpers.assertTrue(sortie:find("KM[6.5]", 1, true) ~= nil, "KM[6.5] reecrit a l'export (" .. tostring(sortie) .. ")")
  return helpers.assertTrue(sortie:find("RE[W+]", 1, true) ~= nil, "RE[W+] reecrit a l'export (" .. tostring(sortie) .. ")")
end))
push(helpers.runTest("go : le komi importe resiste au reglage (export et resultat)", function()
  local noms = suite(9, 4)
  local texte = def.convertir_export("sgf", Partie.nouvelle({
    jeu = "go",
    coups = noms,
    config = {
      taille = 9,
      komi = 6.5
    },
    resultat = "*"
  }))
  local q = def.convertir_import("sgf", texte)
  helpers.assertTrue(q ~= nil, "import reussi")
  helpers.assertTrue(def.rejouer(q.coups, q.config), "reprise de la partie importee")
  helpers.assertEqual(def.config_archive().komi, 6.5, "la partie porte son komi")
  for y = 1, 9 do
    for x = 1, 9 do
      jeu.plateau[y][x] = 0
    end
  end
  local _list_0 = {
    {
      1,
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
      1,
      1
    },
    {
      3,
      1,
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
      6,
      6,
      2
    },
    {
      6,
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
      7,
      2
    },
    {
      6,
      8,
      2
    },
    {
      8,
      6,
      2
    }
  }
  for _index_0 = 1, #_list_0 do
    local _des_0 = _list_0[_index_0]
    local x, y, camp
    x, y, camp = _des_0[1], _des_0[2], _des_0[3]
    jeu.plateau[y][x] = camp
  end
  jeu:passer()
  jeu:passer()
  helpers.assertEqual(def.resultat_partie(), "1-0", "13 contre 12,5 : les noirs gagnent")
  local avant = Go.komi_courant()
  local ok, err = pcall(function()
    Go.poser_komi(7.5)
    helpers.assertEqual(Go.komi_courant(), 7.5, "le reglage a bien change")
    helpers.assertEqual(def.config_archive().komi, 6.5, "la partie garde 6,5")
    helpers.assertEqual(def.resultat_partie(), "1-0", "le resultat garde 6,5")
    local apres = def.convertir_export("sgf", q)
    return helpers.assertTrue(apres:find("KM[6.5]", 1, true) ~= nil, "l'export garde KM[6.5] malgre le reglage (" .. tostring(apres) .. ")")
  end)
  Go.poser_komi(avant)
  if not (ok) then
    return error(err)
  end
end))
push(helpers.runTest("go : un 13x13 importe ne joue PAS sur le goban courant", function()
  local noms = suite(13, 4)
  local texte = def.convertir_export("sgf", Partie.nouvelle({
    jeu = "go",
    coups = noms,
    config = {
      taille = 13
    }
  }))
  jeu:commencer(9)
  jeu:rejouer({
    "e5",
    "f6"
  })
  local aide = jeu:exporter()
  local q = def.convertir_import("sgf", texte)
  helpers.assertTrue(q ~= nil, "import 13x13 accepte depuis une partie 9x9")
  helpers.assertEqual(q.config.taille, 13)
  helpers.assertEqual(jeu:exporter(), aide, "le goban 9x9 est intact")
  helpers.assertEqual(jeu.taille, 9, "la taille courante n'a pas change")
  return helpers.assertEqual(table.concat(jeu:coups(), ","), "e5,f6", "journal courant intact")
end))
push(helpers.runTest("go : config.taille de l'export prime sur le goban courant", function()
  local noms = suite(13, 3)
  jeu:commencer(9)
  local p = Partie.nouvelle({
    jeu = "go",
    coups = noms,
    config = {
      taille = 13
    }
  })
  local texte = def.convertir_export("sgf", p)
  helpers.assertTrue(texte:find("SZ[13]", 1, true) ~= nil, "SZ[13] attendu")
  jeu:commencer(19)
  local texte2 = def.convertir_export("sgf", Partie.nouvelle({
    jeu = "go",
    coups = suite(19, 3)
  }))
  return helpers.assertTrue(texte2:find("SZ[19]", 1, true) ~= nil, "SZ[19] : goban courant")
end))
push(helpers.runTest("go : coup illegal refuse, partie en cours intacte", function()
  jeu:commencer(9)
  jeu:rejouer({
    "e5",
    "f6"
  })
  local aide = jeu:exporter()
  local q, err = def.convertir_import("sgf", "(;GM[1]FF[4]SZ[9];B[aa];W[ab];B[ba];W[aa])")
  helpers.assertEqual(q, nil, "partie refusee")
  helpers.assertTrue(type(err) == "string" and #err > 0, "message d'erreur")
  helpers.assertEqual(jeu:exporter(), aide, "partie en cours intacte apres le refus")
  helpers.assertEqual(table.concat(jeu:coups(), ","), "e5,f6")
  q, err = def.convertir_import("sgf", "(;GM[1]FF[4]SZ[9];B[ee];W[fe];B[ee])")
  helpers.assertEqual(q, nil, "case occupee refusee")
  return helpers.assertEqual(jeu:exporter(), aide, "partie en cours intacte")
end))
push(helpers.runTest("go : un import reussi ne touche pas la partie en cours", function()
  local noms = suite(9, 4)
  jeu:commencer(9)
  jeu:rejouer({
    "c3",
    "d4"
  })
  local aide = jeu:exporter()
  local q = def.convertir_import("sgf", def.convertir_export("sgf", Partie.nouvelle({
    jeu = "go",
    coups = noms
  })))
  helpers.assertTrue(q ~= nil)
  helpers.assertEqual(jeu:exporter(), aide, "partie en cours intacte")
  return helpers.assertEqual(jeu.taille, 9)
end))
push(helpers.runTest("go : texte SGF illisible -> nil et message", function()
  jeu:commencer(9)
  local aide = jeu:exporter()
  for _, texte in ipairs({
    "",
    "pas du sgf",
    "(;GM[2]SZ[9];B[ee])",
    "(;GM[1]SZ[7];B[dd])",
    "(;GM[1]SZ[9];AB[aa];B[ee])"
  }) do
    local q, err = def.convertir_import("sgf", texte)
    helpers.assertEqual(q, nil, "refuse : " .. tostring(tostring(texte)))
    helpers.assertTrue(type(err) == "string" and #err > 0, "message pour " .. tostring(tostring(texte)))
  end
  return helpers.assertEqual(jeu:exporter(), aide, "partie en cours intacte")
end))
push(helpers.runTest("go : coup_vers_brut rend un nom rejouable par jeu\\case", function()
  local AiGo = require("ai_go")
  jeu:commencer(9)
  local position = def.position_ia()
  local _list_0 = {
    1,
    5,
    9,
    40,
    81
  }
  for _index_0 = 1, #_list_0 do
    local coup = _list_0[_index_0]
    local nom = def.coup_vers_brut(coup, position)
    helpers.assertTrue(type(nom) == "string" and #nom > 1, "nom pour le coup " .. tostring(coup))
    local x, y = jeu:case(nom)
    helpers.assertTrue(x ~= nil, tostring(nom) .. " est un nom de case ({=nom})")
    helpers.assertEqual(x + (y - 1) * 9, coup, tostring(nom) .. " redonne le coup " .. tostring(coup))
  end
  helpers.assertEqual((def.coup_vers_brut(0, position)), "pass", "le coup 0 est un passage")
  helpers.assertEqual((def.coup_vers_brut(0)), "pass", "appel en fonction simple (def)")
  for x = 1, 9 do
    for y = 1, 9 do
      helpers.assertEqual((def.coup_vers_brut((y - 1) * 9 + x, position)), jeu:nom_case(x, y), "(" .. tostring(x) .. "," .. tostring(y) .. ")")
    end
  end
end))
push(helpers.runTest("go : coup_vers_brut suit la taille du goban", function()
  jeu:commencer(13)
  local position = def.position_ia()
  helpers.assertEqual((def.coup_vers_brut(1, position)), "a13")
  jeu:commencer(19)
  position = def.position_ia()
  helpers.assertEqual((def.coup_vers_brut(1, position)), "a19")
  return helpers.assertEqual((def.coup_vers_brut(9, position)), "j19", "colonne 9 = « j », sans « i »")
end))
if not helpers.report(results) then
  os.exit(1)
end
return print("All tests passed")
