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
if not helpers.report(results) then
  os.exit(1)
end
return print("All tests passed")
