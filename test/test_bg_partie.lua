local helpers = require("test.helpers")
local Partie = require("bg_partie")
local results = { }
local push
push = function(v)
  results[#results + 1] = v
end
local meme_liste
meme_liste = function(a, b, msg)
  helpers.assertEqual(#a, #b, tostring(tostring(msg or "liste")) .. " : " .. tostring(#a) .. " elements contre " .. tostring(#b))
  for i = 1, #b do
    helpers.assertEqual(a[i], b[i], tostring(tostring(msg or "liste")) .. " : element " .. tostring(i))
  end
  return true
end
local ECHECS = {
  jeu = "echecs",
  date = "20261013-142501",
  blancs = "Humain",
  noirs = "Machine (niveau 5)",
  resultat = "1-0",
  config = {
    machine = true,
    joueur = 1,
    niveau = 5
  },
  coups = {
    "e2e4",
    "e7e5",
    "f1c4",
    "b8c6",
    "d1h5",
    "g8f6",
    "h5f7"
  }
}
push(helpers.runTest("nouvelle : champs par defaut", function()
  local p = Partie.nouvelle({
    jeu = "othello"
  })
  helpers.assertEqual(p.jeu, "othello")
  helpers.assertEqual(p.resultat, "*")
  helpers.assertEqual(#p.coups, 0)
  helpers.assertEqual(p.config.machine, nil)
  helpers.assertEqual(p.config.joueur, nil)
  helpers.assertEqual(p.config.niveau, nil)
  helpers.assertEqual(p.date, nil)
  helpers.assertEqual(p.blancs, nil)
  return helpers.assertEqual(p.noirs, nil)
end))
push(helpers.runTest("serialiser : en-tetes puis ligne de coups", function()
  local texte = Partie.serialiser(ECHECS)
  local lignes
  do
    local _accum_0 = { }
    local _len_0 = 1
    for l in texte:gmatch("[^\n]+") do
      _accum_0[_len_0] = l
      _len_0 = _len_0 + 1
    end
    lignes = _accum_0
  end
  helpers.assertEqual(lignes[1], "[Jeu \"echecs\"]")
  helpers.assertEqual(lignes[2], "[Date \"20261013-142501\"]")
  helpers.assertEqual(lignes[3], "[Blancs \"Humain\"]")
  helpers.assertEqual(lignes[4], "[Noirs \"Machine (niveau 5)\"]")
  helpers.assertEqual(lignes[5], "[Resultat \"1-0\"]")
  helpers.assertEqual(lignes[6], "[Machine \"1\"]")
  helpers.assertEqual(lignes[7], "[Joueur \"1\"]")
  helpers.assertEqual(lignes[8], "[Niveau \"5\"]")
  return helpers.assertEqual(lignes[9], "Coups e2e4|e7e5|f1c4|b8c6|d1h5|g8f6|h5f7")
end))
push(helpers.runTest("aller-retour serialiser/parser, config comprise", function()
  local p = Partie.parser(Partie.serialiser(ECHECS))
  helpers.assertTrue(p ~= nil)
  helpers.assertEqual(p.jeu, ECHECS.jeu)
  helpers.assertEqual(p.date, ECHECS.date)
  helpers.assertEqual(p.blancs, ECHECS.blancs)
  helpers.assertEqual(p.noirs, ECHECS.noirs)
  helpers.assertEqual(p.resultat, ECHECS.resultat)
  meme_liste(p.coups, ECHECS.coups)
  helpers.assertEqual(p.config.machine, true)
  helpers.assertEqual(p.config.joueur, 1)
  helpers.assertEqual(p.config.niveau, 5)
  return helpers.assertEqual(Partie.serialiser(p), Partie.serialiser(ECHECS), "aller-retour stable")
end))
push(helpers.runTest("echappement : guillemets et crochets d'un nom de joueur", function()
  local p = Partie.nouvelle({
    jeu = "dames",
    blancs = 'Ada "Blanche" [L]',
    noirs = 'Paul \\Nuance',
    coups = {
      "a3 b4"
    }
  })
  local texte = Partie.serialiser(p)
  local lignes
  do
    local _accum_0 = { }
    local _len_0 = 1
    for l in texte:gmatch("[^\n]+") do
      _accum_0[_len_0] = l
      _len_0 = _len_0 + 1
    end
    lignes = _accum_0
  end
  helpers.assertEqual(lignes[2], '[Blancs "Ada \\"Blanche\\" [L\\]"]', "ligne Blancs echappee")
  helpers.assertEqual(lignes[3], '[Noirs "Paul \\\\Nuance"]', "antislash double")
  local relu = Partie.parser(texte)
  helpers.assertEqual(relu.blancs, p.blancs)
  return helpers.assertEqual(relu.noirs, p.noirs)
end))
push(helpers.runTest("parser : en-tete inconnu ignore, ordre libre", function()
  local texte = '[Resultat "*"]\n[X "peu importe"]\n[Jeu "othello"]\n[Autre 42]\nCoups f5\n'
  local p = Partie.parser(texte)
  helpers.assertTrue(p ~= nil)
  helpers.assertEqual(p.jeu, "othello")
  meme_liste(p.coups, {
    "f5"
  })
  helpers.assertEqual(p.resultat, "*")
  helpers.assertEqual(p.date, nil)
  helpers.assertEqual(p.config.machine, nil)
  helpers.assertEqual(p.config.joueur, nil)
  return helpers.assertEqual(p.config.niveau, nil)
end))
push(helpers.runTest("parser : fichier sans [Jeu] refuse", function()
  local p, err = Partie.parser("[Date \"20261013-142501\"]\nCoups f5\n")
  helpers.assertEqual(p, nil)
  return helpers.assertTrue((type(err == "string")) and #err > 0, "erreur lisible : " .. tostring(tostring(err)))
end))
push(helpers.runTest("parser : ligne de coups vide = partie vide", function()
  local p = Partie.parser("[Jeu \"rithmomachie\"]\nCoups \n")
  helpers.assertTrue(p ~= nil)
  helpers.assertEqual(#p.coups, 0)
  local p2 = Partie.parser(Partie.serialiser(Partie.nouvelle({
    jeu = "othello"
  })))
  return helpers.assertEqual(#p2.coups, 0)
end))
push(helpers.runTest("parser : fins de ligne CRLF et espaces tolerees", function()
  local texte = "[Jeu \"echecs\"]\r\n[Blancs \"Humain\"]\r\nCoups e2e4|e7e5\r\n"
  local p = Partie.parser(texte)
  helpers.assertTrue(p ~= nil)
  helpers.assertEqual(p.jeu, "echecs")
  helpers.assertEqual(p.blancs, "Humain")
  return meme_liste(p.coups, {
    "e2e4",
    "e7e5"
  })
end))
push(helpers.runTest("parser : resultat hors liste ramene a « * »", function()
  local p = Partie.parser("[Jeu \"latrunculorum\"]\n[Resultat \"n'importe\"]\nCoups d4\n")
  helpers.assertEqual(p.resultat, "*")
  local _list_0 = {
    "1-0",
    "0-1",
    "1/2-1/2",
    "*"
  }
  for _index_0 = 1, #_list_0 do
    local r = _list_0[_index_0]
    helpers.assertEqual(Partie.parser("[Jeu \"x\"]\n[Resultat \"" .. tostring(r) .. "\"]\nCoups \n").resultat, r)
  end
end))
push(helpers.runTest("resultats acceptes par Partie.resultat_connu", function()
  local _list_0 = {
    "1-0",
    "0-1",
    "1/2-1/2",
    "*"
  }
  for _index_0 = 1, #_list_0 do
    local r = _list_0[_index_0]
    helpers.assertTrue(Partie.resultat_connu(r))
  end
  return helpers.assertFalse(Partie.resultat_connu("10-0"))
end))
push(helpers.runTest("nouvelle normalise un resultat invalide", function()
  local p = Partie.nouvelle({
    jeu = "echecs",
    resultat = "bidon"
  })
  return helpers.assertEqual(p.resultat, "*")
end))
push(helpers.runTest("coups : lrawing complet d'un journal de dames", function()
  local p = Partie.nouvelle({
    jeu = "dames",
    coups = {
      "c3 e5 g7",
      "b6 d4"
    }
  })
  local relu = Partie.parser(Partie.serialiser(p))
  return meme_liste(relu.coups, {
    "c3 e5 g7",
    "b6 d4"
  })
end))
local RELIEF = string.rep("0123456789abcdef", 6) .. "0123"
push(helpers.runTest("serialiser : Terrain/Graine/Relief absents -> aucune ligne en trop", function()
  local texte = Partie.serialiser(ECHECS)
  local lignes
  do
    local _accum_0 = { }
    local _len_0 = 1
    for l in texte:gmatch("[^\n]+") do
      _accum_0[_len_0] = l
      _len_0 = _len_0 + 1
    end
    lignes = _accum_0
  end
  helpers.assertEqual(#lignes, 9, "neuf lignes : les huit en-tetes et la ligne de coups")
  for _index_0 = 1, #lignes do
    local l = lignes[_index_0]
    helpers.assertTrue(l:match("^%[Terrain ") == nil, "pas de ligne Terrain : " .. tostring(l))
    helpers.assertTrue(l:match("^%[Graine ") == nil, "pas de ligne Graine : " .. tostring(l))
    helpers.assertTrue(l:match("^%[Relief ") == nil, "pas de ligne Relief : " .. tostring(l))
  end
  return helpers.assertEqual(texte, '[Jeu "echecs"]\n[Date "20261013-142501"]\n[Blancs "Humain"]\n[Noirs "Machine (niveau 5)"]\n[Resultat "1-0"]\n[Machine "1"]\n[Joueur "1"]\n[Niveau "5"]\nCoups e2e4|e7e5|f1c4|b8c6|d1h5|g8f6|h5f7', "texte inchange pour une partie sans ces en-tetes")
end))
push(helpers.runTest("serialiser : Terrain/Graine/Relief ecrits apres Taille", function()
  local p = Partie.nouvelle({
    jeu = "traversal",
    config = {
      machine = false,
      joueur = 1,
      niveau = 3,
      terrain = "Everest",
      graine = 4242,
      relief = RELIEF
    },
    coups = {
      "a1"
    }
  })
  local lignes
  do
    local _accum_0 = { }
    local _len_0 = 1
    for l in Partie.serialiser(p):gmatch("[^\n]+") do
      _accum_0[_len_0] = l
      _len_0 = _len_0 + 1
    end
    lignes = _accum_0
  end
  helpers.assertEqual(lignes[6], '[Terrain "Everest"]', "ligne Terrain")
  helpers.assertEqual(lignes[7], '[Graine "4242"]', "ligne Graine")
  helpers.assertEqual(lignes[8], '[Relief "' .. RELIEF .. '"]', "ligne Relief")
  return helpers.assertEqual(lignes[9], "Coups a1", "la ligne de coups reste la derniere")
end))
push(helpers.runTest("aller-retour : Terrain/Graine/Relief preserves", function()
  local p = Partie.nouvelle({
    jeu = "traversal",
    config = {
      machine = false,
      joueur = 1,
      niveau = 3,
      terrain = "Everest",
      graine = 4242,
      relief = RELIEF
    },
    coups = {
      "a1",
      "b2"
    }
  })
  local relu = Partie.parser(Partie.serialiser(p))
  helpers.assertTrue(relu ~= nil)
  helpers.assertEqual(relu.config.terrain, "Everest", "terrain preserve")
  helpers.assertEqual(relu.config.graine, 4242, "graine preservee (nombre)")
  helpers.assertEqual(relu.config.relief, RELIEF, "relief preserve (chaine de 100 caracteres)")
  helpers.assertEqual(#relu.config.relief, 100, "relief de 100 caracteres")
  return helpers.assertEqual(Partie.serialiser(relu), Partie.serialiser(p), "aller-retour stable")
end))
push(helpers.runTest("parser : en-tetes Terrain/Graine/Relief absents -> config inchangee", function()
  local p = Partie.parser('[Jeu "othello"]\nCoups f5\n')
  helpers.assertTrue(p ~= nil)
  helpers.assertEqual(p.config.terrain, nil, "pas de terrain")
  helpers.assertEqual(p.config.graine, nil, "pas de graine")
  return helpers.assertEqual(p.config.relief, nil, "pas de relief")
end))
push(helpers.runTest("parser : Relief reste une chaine (base 17), Terrain/Graine lisibles", function()
  local texte = '[Jeu "traversal"]\n[Terrain "Alpin"]\n[Graine "0007"]\n[Relief "' .. RELIEF .. '"]\nCoups \n'
  local p = Partie.parser(texte)
  helpers.assertTrue(p ~= nil)
  helpers.assertEqual(p.config.terrain, "Alpin", "terrain textuel")
  helpers.assertEqual(p.config.graine, 7, "graine numerique")
  helpers.assertEqual(p.config.relief, RELIEF, "relief inchange")
  return helpers.assertTrue(type(p.config.relief) == "string", "le relief est une chaine, jamais un nombre")
end))
push(helpers.runTest("parser : relief qui ressemble a un nombre reste une chaine", function()
  local zers = string.rep("0101", 25)
  local p = Partie.parser('[Jeu "traversal"]\n[Relief "' .. zers .. '"]\nCoups \n')
  helpers.assertEqual(p.config.relief, zers, "relief conserve tel quel")
  return helpers.assertTrue(type(p.config.relief) == "string", "toujours une chaine")
end))
push(helpers.runTest("serialiser : Komi absent -> aucune ligne en trop", function()
  local texte = Partie.serialiser(ECHECS)
  return helpers.assertEqual(texte:find("[Komi ", 1, true), nil, "pas de ligne Komi : " .. tostring(texte))
end))
push(helpers.runTest("aller-retour : Komi d'une partie de Go conserve", function()
  local p = Partie.nouvelle({
    jeu = "go",
    config = {
      taille = 9,
      komi = 6.5
    },
    coups = {
      "d4"
    }
  })
  local texte = Partie.serialiser(p)
  helpers.assertTrue(texte:find('[Komi "6.5"]', 1, true) ~= nil, "ligne Komi ecrite (" .. tostring(texte) .. ")")
  local q = Partie.parser(texte)
  helpers.assertTrue(q ~= nil)
  helpers.assertEqual(q.config.komi, 6.5, "komi relu comme nombre")
  helpers.assertEqual(q.config.taille, 9, "taille toujours relue")
  return helpers.assertEqual(Partie.serialiser(q), texte, "aller-retour stable")
end))
local ORIGINE1 = "R16+T25+T36+C49+C64"
local ORIGINE2 = "R1+R4+T9+T16+C25+C36"
push(helpers.runTest("serialiser : Origine1/Origine2 absentes -> aucune ligne en trop", function()
  local texte = Partie.serialiser(ECHECS)
  helpers.assertEqual(texte:find("[Origine1 ", 1, true), nil, "pas de ligne Origine1")
  return helpers.assertEqual(texte:find("[Origine2 ", 1, true), nil, "pas de ligne Origine2")
end))
push(helpers.runTest("aller-retour : Origine1/Origine2 preservees", function()
  local p = Partie.nouvelle({
    jeu = "rithmomachia",
    config = {
      machine = false,
      joueur = 1,
      niveau = 5,
      origine1 = ORIGINE1,
      origine2 = ORIGINE2
    },
    coups = {
      "h15h14"
    }
  })
  local texte = Partie.serialiser(p)
  helpers.assertTrue(texte:find("[Origine1 \"" .. tostring(ORIGINE1) .. "\"]", 1, true) ~= nil, "ligne Origine1 ecrite (" .. tostring(texte) .. ")")
  helpers.assertTrue(texte:find("[Origine2 \"" .. tostring(ORIGINE2) .. "\"]", 1, true) ~= nil, "ligne Origine2 ecrite (" .. tostring(texte) .. ")")
  local q = Partie.parser(texte)
  helpers.assertTrue(q ~= nil)
  helpers.assertEqual(q.config.origine1, ORIGINE1, "origine du camp B relue comme chaine")
  helpers.assertEqual(q.config.origine2, ORIGINE2, "origine du camp N relue comme chaine")
  return helpers.assertEqual(Partie.serialiser(q), texte, "aller-retour stable")
end))
push(helpers.runTest("parser : en-tetes Origine absents -> config inchangee", function()
  local q = Partie.parser('[Jeu "rithmomachia"]\nCoups \n')
  helpers.assertTrue(q ~= nil)
  helpers.assertEqual(q.config.origine1, nil, "pas d'origine B dans une archive ancienne")
  return helpers.assertEqual(q.config.origine2, nil, "pas d'origine N dans une archive ancienne")
end))
if not helpers.report(results) then
  os.exit(1)
end
return print("All tests passed")
