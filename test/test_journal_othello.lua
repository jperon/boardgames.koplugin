local helpers = require("test.helpers")
local faux = require("test.faux_koreader")
local Notation = require("bg_notation")
local Oth = require("bg_othello")
local def = require("board_games_othello").def
local results = { }
local push
push = function(v)
  results[#results + 1] = v
end
local SAV = "./tests/tmp/othello.sav"
os.execute("mkdir -p tests/tmp")
local jouer
jouer = function(nom)
  local x, y = Notation.case(nom, 8, 8, true)
  if not (x) then
    return false
  end
  if not (Oth:verifier_coup(x, y)) then
    return false
  end
  Oth:placer(x, y)
  return true
end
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
local rejouer_partie_avec_passage
rejouer_partie_avec_passage = function()
  Oth:commencer()
  for _index_0 = 1, #PARTIE_AVEC_PASSAGE do
    local nom = PARTIE_AVEC_PASSAGE[_index_0]
    if not (jouer(nom)) then
      break
    end
  end
  return #def.coups(), Oth:afficher()
end
push(helpers.runTest("othello : la premiere ouverture noire est f5 et elle est journalisee", function()
  Oth:commencer()
  helpers.assertEqual(Oth.joueur, 2, "les noirs commencent")
  helpers.assertEqual(#def.coups(), 0, "journal vide")
  helpers.assertTrue(Oth:verifier_coup(6, 5, "f5 est legal"))
  helpers.assertTrue(jouer("f5"))
  helpers.assertEqual(#def.coups(), 1)
  helpers.assertEqual(def.coups()[1], "f5")
  helpers.assertEqual(def.coups()[1], Notation.nom(6, 5, 8, true))
  helpers.assertEqual(def.noter_dernier(), "Dernier coup : noirs f5")
  return helpers.assertEqual(Oth.joueur, 1)
end))
push(helpers.runTest("othello : coups! apres trois coups, en copie", function()
  Oth:commencer()
  jouer("f5")
  jouer("d6")
  jouer("c5")
  local liste = def.coups()
  helpers.assertEqual(#liste, 3)
  helpers.assertEqual(liste[1], "f5")
  helpers.assertEqual(liste[2], "d6")
  helpers.assertEqual(liste[3], "c5")
  liste[1] = "z9"
  helpers.assertEqual(def.coups()[1], "f5", "coups! renvoie une copie")
  return helpers.assertEqual(def.noter_dernier(), "Dernier coup : noirs c5")
end))
push(helpers.runTest("othello : coup illegal non journalise, pas de dernier coup", function()
  Oth:commencer()
  helpers.assertFalse(jouer("a1", "a1 n'est pas un coup legal"))
  helpers.assertEqual(#def.coups(), 0)
  helpers.assertEqual(def.noter_dernier(), nil, "rien joue -> pas de ligne")
  helpers.assertTrue(jouer("f5"))
  helpers.assertFalse(jouer("c6", "c6 n'est pas legal pour les blancs apres f5"))
  helpers.assertEqual(#def.coups(), 1)
  return helpers.assertEqual(def.noter_dernier(), "Dernier coup : noirs f5")
end))
push(helpers.runTest("othello : passer n'est pas un coup", function()
  local n, plateau = rejouer_partie_avec_passage()
  helpers.assertEqual(n, 59)
  helpers.assertEqual(Oth.joueur, 1, "trait aux blancs")
  local cp, fini = Oth:coup_possible()
  helpers.assertFalse(cp, "les blancs n'ont aucun coup")
  helpers.assertFalse(fini, "ce n'est pas la fin de partie")
  helpers.assertEqual(Oth:passer(), 2)
  helpers.assertEqual(#def.coups(), 59, "le passage n'ajoute pas d'entree")
  return helpers.assertTrue(Oth:coup_possible(), "l'adversaire peut rejouer")
end))
push(helpers.runTest("othello : exporter/importer aller-retour conserve journal et camps", function()
  Oth:commencer()
  jouer("f5")
  jouer("d6")
  local instantane = def.exporter()
  local plateau_attendu = Oth:afficher()
  jouer("c5")
  helpers.assertEqual(#def.coups(), 3)
  helpers.assertTrue(def.importer(instantane))
  helpers.assertEqual(Oth:afficher(), plateau_attendu)
  helpers.assertEqual(def.exporter(), instantane, "import/export idempotents")
  return helpers.assertEqual(def.noter_dernier(), "Dernier coup : blancs d6")
end))
push(helpers.runTest("othello : import d'un instantane vide (partie neuve)", function()
  Oth:commencer()
  local vide = def.exporter()
  jouer("f5")
  helpers.assertTrue(def.importer(vide))
  helpers.assertEqual(#def.coups(), 0)
  helpers.assertEqual(def.noter_dernier(), nil)
  return helpers.assertEqual(Oth.joueur, 2)
end))
push(helpers.runTest("othello : annulation (instantane anterieur)", function()
  Oth:commencer()
  local avant = def.exporter()
  jouer("f5")
  local coup1 = def.coups()[1]
  local avant2 = def.exporter()
  jouer("d6")
  helpers.assertEqual(#def.coups(), 2)
  helpers.assertTrue(def.importer(avant2))
  helpers.assertEqual(#def.coups(), 1)
  helpers.assertEqual(def.coups()[1], coup1)
  helpers.assertEqual(def.noter_dernier(), "Dernier coup : noirs f5")
  helpers.assertEqual(Oth.joueur, 1, "trait revenu au moment de l'instantane")
  helpers.assertTrue(def.importer(avant))
  return helpers.assertEqual(#def.coups(), 0)
end))
push(helpers.runTest("othello : importer refuse une chaine invalide", function()
  Oth:commencer()
  helpers.assertFalse(def.importer(nil))
  helpers.assertFalse(def.importer(""))
  return helpers.assertFalse(def.importer("pas un instantane"))
end))
push(helpers.runTest("othello : rejouer! ∘ coups! = identite sur une partie complete", function()
  local liste = partie_aleatoire(20261013, 64)
  helpers.assertTrue(#liste >= 20, "partie serieuse (" .. tostring(#liste) .. " coups)")
  local plateau_attendu = Oth:afficher()
  local joueur_attendu = Oth.joueur
  local aide = def.exporter()
  helpers.assertTrue(def.rejouer(liste))
  local a_jouer
  do
    local _accum_0 = { }
    local _len_0 = 1
    for _index_0 = 1, #liste do
      local nom = liste[_index_0]
      _accum_0[_len_0] = nom
      _len_0 = _len_0 + 1
    end
    a_jouer = _accum_0
  end
  helpers.assertEqual(#a_jouer, #liste, "rejouer! ne consume pas la liste")
  helpers.assertEqual(table.concat(def.coups(), ","), table.concat(liste, ","))
  helpers.assertEqual(Oth:afficher(), plateau_attendu)
  helpers.assertEqual(Oth.joueur, joueur_attendu)
  return helpers.assertEqual(def.exporter(), aide)
end))
push(helpers.runTest("othello : rejouer! sur une partie comportant un passage", function()
  local n, plateau_attendu = rejouer_partie_avec_passage()
  helpers.assertEqual(n, 59)
  local copie
  do
    local _accum_0 = { }
    local _len_0 = 1
    for _index_0 = 1, #PARTIE_AVEC_PASSAGE do
      local nom = PARTIE_AVEC_PASSAGE[_index_0]
      _accum_0[_len_0] = nom
      _len_0 = _len_0 + 1
    end
    copie = _accum_0
  end
  local aide = Oth:afficher()
  helpers.assertTrue(def.rejouer(copie))
  helpers.assertEqual(table.concat(def.coups(), ","), table.concat(PARTIE_AVEC_PASSAGE, ","))
  helpers.assertEqual(Oth:afficher(), aide)
  helpers.assertEqual(plateau_attendu, aide)
  helpers.assertFalse(Oth:coup_possible(), "les blancs repassent encore")
  helpers.assertEqual(Oth:passer(), 2)
  return helpers.assertEqual(#def.coups(), 59)
end))
push(helpers.runTest("othello : rejouer! renvoie faux au premier coup illegal", function()
  Oth:commencer()
  helpers.assertFalse(def.rejouer({
    "f5",
    "a1"
  }, "a1 est illegal apres f5"))
  helpers.assertFalse(def.rejouer({
    "z9"
  }, "nom hors plateau"))
  helpers.assertFalse(def.rejouer({
    "f5",
    "f5"
  }, "le meme coup deux fois"))
  return helpers.assertTrue(#def.coups() <= 1)
end))
push(helpers.runTest("othello : l'export d'instantane est inchange par une conversion f5", function()
  Oth:commencer()
  jouer("f5")
  jouer("d6")
  local aide = def.exporter()
  local F5 = require("bg_f5")
  local Partie = require("bg_partie")
  helpers.assertEqual(def.convertir_export("f5", Partie.nouvelle({
    jeu = "othello",
    coups = def.coups()
  })), "f5d6")
  local partie = def.convertir_import("f5", "F5 D6 C3")
  helpers.assertTrue(partie ~= nil)
  helpers.assertEqual(def.exporter(), aide, "l'import f5 laisse la partie en cours intacte")
  helpers.assertEqual(#def.coups(), 2)
  local illegale = def.convertir_import("f5", "f5d6a1")
  helpers.assertEqual(illegale, nil)
  helpers.assertEqual(def.exporter(), aide, "un echec d'import laisse aussi la partie intacte")
  helpers.assertTrue(def.rejouer({
    "f5",
    "d6",
    "c3"
  }))
  helpers.assertEqual(table.concat(def.coups(), ","), "f5,d6,c3")
  return helpers.assertEqual(def.noter_dernier(), "Dernier coup : noirs c3")
end))
push(helpers.runTest("othello : pas d'orientation (le plateau ne se retourne pas)", function()
  return helpers.assertEqual(def.orientation, nil)
end))
push(helpers.runTest("othello : sauver/charger conserve le journal", function()
  os.remove(SAV)
  Oth:commencer()
  jouer("f5")
  jouer("d6")
  local plateau_attendu = Oth:afficher()
  local joueur_attendu = Oth.joueur
  Oth:sauver()
  Oth:commencer()
  helpers.assertEqual(#def.coups(), 0)
  Oth:charger()
  helpers.assertEqual(table.concat(def.coups(), ","), "f5,d6")
  helpers.assertEqual(def.noter_dernier(), "Dernier coup : blancs d6")
  helpers.assertEqual(Oth:afficher(), plateau_attendu)
  helpers.assertEqual(Oth.joueur, joueur_attendu)
  return os.remove(SAV)
end))
local remplir
remplir = function(c1, c2, nb1)
  Oth:commencer()
  for y = 1, 8 do
    for x = 1, 8 do
      Oth.plateau[y][x] = c1
    end
  end
  local k = 0
  for y = 1, 8 do
    for x = 1, 8 do
      if k < nb1 then
        Oth.plateau[y][x] = c2
        k = k + 1
      end
    end
  end
  return true
end
push(helpers.runTest("othello : resultat_partie — blancs plus nombreux (1-0)", function()
  remplir(2, 1, 33)
  helpers.assertTrue((select(2, Oth:coup_possible())), "plateau plein = finie")
  return helpers.assertEqual(def.resultat_partie(), "1-0")
end))
push(helpers.runTest("othello : resultat_partie — noirs plus nombreux (0-1)", function()
  remplir(1, 2, 33)
  helpers.assertTrue((select(2, Oth:coup_possible())), "plateau plein = finie")
  return helpers.assertEqual(def.resultat_partie(), "0-1")
end))
push(helpers.runTest("othello : resultat_partie — égalité (1/2-1/2)", function()
  remplir(1, 2, 32)
  helpers.assertTrue((select(2, Oth:coup_possible())), "plateau plein = finie")
  return helpers.assertEqual(def.resultat_partie(), "1/2-1/2")
end))
push(helpers.runTest("othello : resultat_partie — nil si la partie n'est pas finie", function()
  Oth:commencer()
  helpers.assertFalse((select(2, Oth:coup_possible())), "partie en cours")
  return helpers.assertEqual(def.resultat_partie(), nil, "nil tant que non finie")
end))
if not helpers.report(results) then
  os.exit(1)
end
return print("All tests passed")
