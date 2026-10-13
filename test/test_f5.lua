local helpers = require("test.helpers")
local faux = require("test.faux_koreader")
local F5 = require("bg_f5")
local Oth = require("bg_othello")
local Notation = require("bg_notation")
local Partie = require("bg_partie")
local def = require("board_games_othello").def
local results = { }
local push
push = function(v)
  results[#results + 1] = v
end
os.execute("mkdir -p tests/tmp")
local PARTIE_AVEC_PASSAGE = {
  "c4",
  "c5",
  "e6",
  "f5",
  "g4",
  "f7",
  "g8",
  "g5",
  "b5",
  "e7",
  "d7",
  "c3",
  "c2",
  "e3",
  "d3",
  "b6",
  "f3",
  "b4",
  "a4",
  "g3",
  "h5",
  "g6",
  "b7",
  "b3",
  "g2",
  "e2",
  "g7",
  "d1",
  "f6",
  "a7",
  "f2",
  "a5",
  "c1",
  "f1",
  "a6",
  "c7",
  "a8",
  "h7",
  "f8",
  "g1",
  "f4",
  "d2",
  "d6",
  "b1",
  "c8",
  "c6",
  "b2",
  "b8",
  "h3",
  "a2",
  "h6",
  "d8",
  "e1",
  "a3",
  "h8",
  "h4",
  "e8",
  "h2",
  "h1"
}
local PLATEAU_F5_D6_C3 = table.concat({
  "00000000",
  "00000000",
  "00200000",
  "00022000",
  "00012200",
  "00010000",
  "00000000",
  "00000000"
}, "\n")
local partie_aleatoire
partie_aleatoire = function(graine, max_coups)
  math.randomseed(graine)
  Oth:commencer()
  local liste = { }
  for _ = 1, max_coups do
    local _continue_0 = false
    repeat
      if not (Oth:coup_possible()) then
        if not (Oth:passer()) then
          break
        end
        _continue_0 = true
        break
      end
      local legaux = { }
      for y = 1, 8 do
        for x = 1, 8 do
          if Oth:verifier_coup(x, y) then
            legaux[#legaux + 1] = {
              x,
              y
            }
          end
        end
      end
      if #legaux == 0 then
        break
      end
      local choix = legaux[math.random(#legaux)]
      liste[#liste + 1] = Notation.nom(choix[1], choix[2], 8, true)
      Oth:placer(choix[1], choix[2])
      _continue_0 = true
    until true
    if not _continue_0 then
      break
    end
  end
  return liste
end
push(helpers.runTest("f5 : exporter concatene les noms de cases", function()
  helpers.assertEqual((F5.exporter({
    "f5",
    "d6",
    "c5"
  })), "f5d6c5")
  local vide = F5.exporter({ })
  helpers.assertEqual(vide, "", "partie vide")
  local un_seul = F5.exporter({
    "f5"
  })
  return helpers.assertEqual(un_seul, "f5")
end))
push(helpers.runTest("f5 : importer la suite, en minuscules", function()
  local suite
  suite = function(t)
    return table.concat(F5.importer(t), ",")
  end
  helpers.assertEqual((suite("f5d6c5")), "f5,d6,c5")
  helpers.assertEqual((suite("F5D6C3")), "f5,d6,c3", "majuscules")
  local vide = suite("")
  helpers.assertEqual(vide, "", "texte vide -> partie vide")
  local absent = F5.importer(nil)
  return helpers.assertEqual(absent, nil, "nil n'est pas une suite")
end))
push(helpers.runTest("f5 : importer ignore espaces, tabulations et retours a la ligne", function()
  local texte = "f5 d6\nc3\tE6\r\nf4  "
  local lus = F5.importer(texte)
  return helpers.assertEqual(table.concat(lus, ","), "f5,d6,c3,e6,f4")
end))
push(helpers.runTest("f5 : un nom hors plateau est refuse", function()
  local coups, err = F5.importer("f5z9")
  helpers.assertEqual(coups, nil)
  helpers.assertTrue(type(err) == "string" and #err > 0, "erreur lisible : " .. tostring(tostring(err)))
  helpers.assertTrue((err:find("z9")) ~= nil, "l'erreur cite le nom fautif (" .. tostring(err) .. ")")
  local hors
  hors = function(t)
    return F5.importer(t) == nil
  end
  helpers.assertTrue(hors("f5a9", "rangée 9 hors plateau"))
  helpers.assertTrue(hors("f5i1", "colonne i absente"))
  helpers.assertTrue(hors("f5 12", "« 12 » n'est pas un nom de case"))
  return helpers.assertTrue(hors("f5,d6", "un séparateur inattendu est refusé"))
end))
push(helpers.runTest("othello : un seul format d'echange, f5, extension txt", function()
  local formats = def.formats_echange()
  helpers.assertEqual(#formats, 1)
  helpers.assertEqual(formats[1].id, "f5")
  helpers.assertEqual(formats[1].extension, "txt")
  return helpers.assertTrue(#(formats[1].libelle) > 0)
end))
push(helpers.runTest("othello : convertir_export ecrit la suite de la partie", function()
  local partie = Partie.nouvelle({
    jeu = "othello",
    coups = {
      "f5",
      "d6",
      "c5"
    }
  })
  helpers.assertEqual(def.convertir_export("f5", partie), "f5d6c5")
  helpers.assertEqual(def.convertir_export("f5", Partie.nouvelle({
    jeu = "othello"
  })), "")
  local texte, err = def.convertir_export("pgn", partie)
  helpers.assertEqual(texte, nil, "format inconnu refuse")
  return helpers.assertTrue(type(err) == "string" and #err > 0)
end))
push(helpers.runTest("othello : convertir_import rend une partie rejouable", function()
  Oth:commencer()
  local aide = def.exporter()
  local partie = def.convertir_import("f5", "F5D6 C3")
  helpers.assertEqual(type(partie), "table")
  helpers.assertEqual(table.concat(partie.coups, ","), "f5,d6,c3")
  helpers.assertEqual(partie.jeu, "othello")
  helpers.assertEqual(partie.resultat, "*")
  helpers.assertEqual(def.exporter(), aide, "l'import n'a pas touche la partie en cours")
  helpers.assertTrue(def.rejouer(partie.coups))
  helpers.assertEqual(table.concat(def.coups(), ","), "f5,d6,c3")
  helpers.assertEqual(Oth:afficher(), PLATEAU_F5_D6_C3)
  return helpers.assertEqual(def.noter_dernier(), "Dernier coup : noirs c3")
end))
push(helpers.runTest("othello : un coup illegal donne une erreur lisible, partie intacte", function()
  local aide = def.exporter()
  local partie, err = def.convertir_import("f5", "f5a1")
  helpers.assertEqual(partie, nil)
  helpers.assertTrue((err:find("2")) ~= nil, "l'erreur situe le coup (" .. tostring(err) .. ")")
  helpers.assertTrue((err:find("a1")) ~= nil, "l'erreur cite la case (" .. tostring(err) .. ")")
  helpers.assertEqual(def.exporter(), aide, "partie en cours inchangee")
  helpers.assertEqual(#def.coups(), 3, "les trois coups precedents restent")
  partie, err = def.convertir_import("f5", "z9a1")
  helpers.assertEqual(partie, nil, "un nom hors plateau est refuse a l'import")
  helpers.assertTrue((err:find("z9")) ~= nil, "l'erreur cite z9 (" .. tostring(err) .. ")")
  local texte
  texte, err = def.convertir_import("pdn", "f5")
  helpers.assertEqual(texte, nil, "format inconnu refuse")
  return helpers.assertTrue(type(err) == "string" and #err > 0)
end))
push(helpers.runTest("othello : aller-retour sur la partie comportant un passage", function()
  helpers.assertTrue(def.rejouer(PARTIE_AVEC_PASSAGE))
  helpers.assertFalse(Oth:coup_possible(), "les blancs doivent passer")
  helpers.assertEqual(Oth:passer(), 2)
  local plateau_attendu = Oth:afficher()
  local texte = F5.exporter(PARTIE_AVEC_PASSAGE)
  helpers.assertEqual(#texte, 2 * 59, "deux caracteres par coup")
  local aide = def.exporter()
  local partie, err = def.convertir_import("f5", texte)
  helpers.assertTrue(partie ~= nil, "import : " .. tostring(tostring(err)))
  helpers.assertEqual(#partie.coups, 59)
  helpers.assertEqual(table.concat(partie.coups, ","), table.concat(PARTIE_AVEC_PASSAGE, ","))
  helpers.assertEqual(def.exporter(), aide, "l'import n'a pas touche la partie en cours")
  helpers.assertTrue(def.rejouer(partie.coups))
  helpers.assertEqual(Oth:afficher(), plateau_attendu)
  helpers.assertFalse(Oth:coup_possible(), "les blancs repassent")
  helpers.assertEqual(Oth:passer(), 2)
  return helpers.assertEqual(#def.coups(), 59, "le passage n'est pas un coup")
end))
push(helpers.runTest("othello : dix parties aleatoires font un aller-retour exact", function()
  for graine = 20261013, 20261022 do
    local liste = partie_aleatoire(graine, 64)
    helpers.assertTrue(#liste >= 20, "partie serieuse (" .. tostring(graine) .. " : " .. tostring(#liste) .. " coups)")
    local plateau_attendu = Oth:afficher()
    local suite = F5.exporter(liste)
    local partie = def.convertir_import("f5", suite)
    helpers.assertTrue(partie ~= nil, "import (" .. tostring(graine) .. ")")
    local attendu = table.concat(liste, ",")
    local obtenu = table.concat(partie.coups, ",")
    helpers.assertEqual(obtenu, attendu, "aller-retour exact (" .. tostring(graine) .. ")")
    helpers.assertTrue(def.rejouer(partie.coups))
    helpers.assertEqual(Oth:afficher(), plateau_attendu, "rejeu identique (" .. tostring(graine) .. ")")
  end
end))
if not helpers.report(results) then
  os.exit(1)
end
return print("All tests passed")
