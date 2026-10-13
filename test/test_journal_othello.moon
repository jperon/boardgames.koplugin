-- test/test_journal_othello.moon
-- Journal des coups de l'othello (Lot 1) : `bg_othello` tient la liste des
-- cases jouees et le camp correspondant ; `board_games_othello.def` expose le
-- contrat commun (coups! / rejouer! / noter_dernier!) et fait entrer le
-- journal dans l'instantane d'annulation (exporter/importer) et dans le .sav.
--
-- Notation : rangee = y (Othello, `depuis_haut`), comme `Notation.nom x, y, 8, true`.
-- Un passage n'est PAS un coup ; l'othello ne se retourne pas (pas
-- d'orientation).
helpers = require "test.helpers"
faux = require "test.faux_koreader"

Notation = require "bg_notation"
Oth = require "bg_othello"
def = require("board_games_othello").def

results = {}
push = (v) -> results[#results + 1] = v

SAV = "./tests/tmp/othello.sav"
os.execute "mkdir -p tests/tmp"

-- Joue une case nommee si elle est legale ; vrai si le coup a ete joue.
jouer = (nom) ->
  x, y = Notation.case nom, 8, 8, true
  return false unless x
  return false unless Oth\verifier_coup x, y
  Oth\placer x, y
  true

-- Partie complete aleatoire, trait par trait (le jeu passe lui-meme quand un
-- camp n'a rien) : renvoie la liste des cases jouees.
partie_aleatoire = (graine, max_coups) ->
  math.randomseed graine
  Oth\commencer!
  liste = {}
  for _ = 1, max_coups
    unless Oth\coup_possible!
      unless Oth\passer!
        break
      continue
    legaux = {}
    for y = 1, 8
      for x = 1, 8
        legaux[#legaux + 1] = {x, y} if Oth\verifier_coup x, y
    break if #legaux == 0
    choix = legaux[math.random #legaux]
    liste[#liste + 1] = Notation.nom choix[1], choix[2], 8, true
    Oth\placer choix[1], choix[2]
  liste

-- Partie deterministe de 59 coups aboutissant a une position ou les BLANCS
-- n'ont aucun coup : ils doivent passer, sans que cela soit un coup.
PARTIE_AVEC_PASSAGE = {"c4","c5","e6","f5","g4","f7","g8","g5","b5","e7",
  "d7","c3","c2","e3","d3","b6","f3","b4","a4","g3","h5","g6","b7","b3","g2",
  "e2","g7","d1","f6","a7","f2","a5","c1","f1","a6","c7","a8","h7","f8","g1",
  "f4","d2","d6","b1","c8","c6","b2","b8","h3","a2","h6","d8","e1","a3","h8",
  "h4","e8","h2","h1"}

rejouer_partie_avec_passage = ->
  Oth\commencer!
  for nom in *PARTIE_AVEC_PASSAGE
    break unless jouer nom
  #def.coups!, Oth\afficher!

-- ===========================================================================
-- Journal du moteur
-- ===========================================================================

push helpers.runTest "othello : la premiere ouverture noire est f5 et elle est journalisee", ->
  Oth\commencer!
  helpers.assertEqual Oth.joueur, 2, "les noirs commencent"
  helpers.assertEqual #def.coups!, 0, "journal vide"
  helpers.assertTrue Oth\verifier_coup 6, 5, "f5 est legal"
  helpers.assertTrue jouer "f5"
  helpers.assertEqual #def.coups!, 1
  helpers.assertEqual def.coups![1], "f5"
  helpers.assertEqual def.coups![1], Notation.nom 6, 5, 8, true
  helpers.assertEqual def.noter_dernier!, "Dernier coup : noirs f5"
  helpers.assertEqual Oth.joueur, 1

push helpers.runTest "othello : coups! apres trois coups, en copie", ->
  Oth\commencer!
  jouer "f5"
  jouer "d6"
  jouer "c5"
  liste = def.coups!
  helpers.assertEqual #liste, 3
  helpers.assertEqual liste[1], "f5"
  helpers.assertEqual liste[2], "d6"
  helpers.assertEqual liste[3], "c5"
  liste[1] = "z9"
  helpers.assertEqual def.coups![1], "f5", "coups! renvoie une copie"
  helpers.assertEqual def.noter_dernier!, "Dernier coup : noirs c5"

push helpers.runTest "othello : coup illegal non journalise, pas de dernier coup", ->
  Oth\commencer!
  helpers.assertFalse jouer "a1", "a1 n'est pas un coup legal"
  helpers.assertEqual #def.coups!, 0
  helpers.assertEqual def.noter_dernier!, nil, "rien joue -> pas de ligne"
  helpers.assertTrue jouer "f5"
  helpers.assertFalse jouer "c6", "c6 n'est pas legal pour les blancs apres f5"
  helpers.assertEqual #def.coups!, 1
  helpers.assertEqual def.noter_dernier!, "Dernier coup : noirs f5"

push helpers.runTest "othello : passer n'est pas un coup", ->
  n, plateau = rejouer_partie_avec_passage!
  helpers.assertEqual n, 59
  helpers.assertEqual Oth.joueur, 1, "trait aux blancs"
  cp, fini = Oth\coup_possible!
  helpers.assertFalse cp, "les blancs n'ont aucun coup"
  helpers.assertFalse fini, "ce n'est pas la fin de partie"
  helpers.assertEqual Oth\passer!, 2
  helpers.assertEqual #def.coups!, 59, "le passage n'ajoute pas d'entree"
  helpers.assertTrue Oth\coup_possible!, "l'adversaire peut rejouer"

-- ===========================================================================
-- Contrat du def
-- ===========================================================================

push helpers.runTest "othello : exporter/importer aller-retour conserve journal et camps", ->
  Oth\commencer!
  jouer "f5"
  jouer "d6"
  instantane = def.exporter!
  plateau_attendu = Oth\afficher!
  jouer "c5"
  helpers.assertEqual #def.coups!, 3
  helpers.assertTrue def.importer instantane
  helpers.assertEqual Oth\afficher!, plateau_attendu
  helpers.assertEqual def.exporter!, instantane, "import/export idempotents"
  helpers.assertEqual def.noter_dernier!, "Dernier coup : blancs d6"

push helpers.runTest "othello : import d'un instantane vide (partie neuve)", ->
  Oth\commencer!
  vide = def.exporter!
  jouer "f5"
  helpers.assertTrue def.importer vide
  helpers.assertEqual #def.coups!, 0
  helpers.assertEqual def.noter_dernier!, nil
  helpers.assertEqual Oth.joueur, 2

push helpers.runTest "othello : annulation (instantane anterieur)", ->
  Oth\commencer!
  avant = def.exporter!
  jouer "f5"
  coup1 = def.coups![1]
  avant2 = def.exporter!
  jouer "d6"
  helpers.assertEqual #def.coups!, 2
  helpers.assertTrue def.importer avant2
  helpers.assertEqual #def.coups!, 1
  helpers.assertEqual def.coups![1], coup1
  helpers.assertEqual def.noter_dernier!, "Dernier coup : noirs f5"
  helpers.assertEqual Oth.joueur, 1, "trait revenu au moment de l'instantane"
  helpers.assertTrue def.importer avant
  helpers.assertEqual #def.coups!, 0

push helpers.runTest "othello : importer refuse une chaine invalide", ->
  Oth\commencer!
  helpers.assertFalse def.importer nil
  helpers.assertFalse def.importer ""
  helpers.assertFalse def.importer "pas un instantane"

push helpers.runTest "othello : rejouer! ∘ coups! = identite sur une partie complete", ->
  liste = partie_aleatoire 20261013, 64
  helpers.assertTrue #liste >= 20, "partie serieuse (#{#liste} coups)"
  plateau_attendu = Oth\afficher!
  joueur_attendu = Oth.joueur
  aide = def.exporter!
  helpers.assertTrue def.rejouer liste
  a_jouer = [nom for nom in *liste]
  helpers.assertEqual #a_jouer, #liste, "rejouer! ne consume pas la liste"
  helpers.assertEqual table.concat(def.coups!, ","), table.concat liste, ","
  helpers.assertEqual Oth\afficher!, plateau_attendu
  helpers.assertEqual Oth.joueur, joueur_attendu
  helpers.assertEqual def.exporter!, aide

push helpers.runTest "othello : rejouer! sur une partie comportant un passage", ->
  n, plateau_attendu = rejouer_partie_avec_passage!
  helpers.assertEqual n, 59
  copie = [nom for nom in *PARTIE_AVEC_PASSAGE]
  aide = Oth\afficher!
  helpers.assertTrue def.rejouer copie
  helpers.assertEqual table.concat(def.coups!, ","), table.concat PARTIE_AVEC_PASSAGE, ","
  helpers.assertEqual Oth\afficher!, aide
  helpers.assertEqual plateau_attendu, aide
  helpers.assertFalse Oth\coup_possible!, "les blancs repassent encore"
  helpers.assertEqual Oth\passer!, 2
  helpers.assertEqual #def.coups!, 59

push helpers.runTest "othello : rejouer! renvoie faux au premier coup illegal", ->
  Oth\commencer!
  helpers.assertFalse def.rejouer {"f5", "a1"}, "a1 est illegal apres f5"
  helpers.assertFalse def.rejouer {"z9"}, "nom hors plateau"
  helpers.assertFalse def.rejouer {"f5", "f5"}, "le meme coup deux fois"
  helpers.assertTrue #def.coups! <= 1

push helpers.runTest "othello : l'export d'instantane est inchange par une conversion f5", ->
  Oth\commencer!
  jouer "f5"
  jouer "d6"
  aide = def.exporter!
  F5 = require "bg_f5"
  Partie = require "bg_partie"
  helpers.assertEqual def.convertir_export("f5", Partie.nouvelle {jeu: "othello", coups: def.coups!}), "f5d6"
  partie = def.convertir_import "f5", "F5 D6 C3"
  helpers.assertTrue partie ~= nil
  helpers.assertEqual def.exporter!, aide, "l'import f5 laisse la partie en cours intacte"
  helpers.assertEqual #def.coups!, 2
  illegale = def.convertir_import "f5", "f5d6a1"
  helpers.assertEqual illegale, nil
  helpers.assertEqual def.exporter!, aide, "un echec d'import laisse aussi la partie intacte"
  helpers.assertTrue def.rejouer {"f5","d6","c3"}
  helpers.assertEqual table.concat(def.coups!, ","), "f5,d6,c3"
  helpers.assertEqual def.noter_dernier!, "Dernier coup : noirs c3"

push helpers.runTest "othello : pas d'orientation (le plateau ne se retourne pas)", ->
  helpers.assertEqual def.orientation, nil

-- ===========================================================================
-- Persistance du .sav
-- ===========================================================================

push helpers.runTest "othello : sauver/charger conserve le journal", ->
  os.remove SAV
  Oth\commencer!
  jouer "f5"
  jouer "d6"
  plateau_attendu = Oth\afficher!
  joueur_attendu = Oth.joueur
  Oth\sauver!
  Oth\commencer!
  helpers.assertEqual #def.coups!, 0
  Oth\charger!
  helpers.assertEqual table.concat(def.coups!, ","), "f5,d6"
  helpers.assertEqual def.noter_dernier!, "Dernier coup : blancs d6"
  helpers.assertEqual Oth\afficher!, plateau_attendu
  helpers.assertEqual Oth.joueur, joueur_attendu
  os.remove SAV

-- Remplit le plateau avec nb1 cases de couleur `c1` et le reste de `c2`.
remplir = (c1, c2, nb1) ->
  Oth\commencer!
  for y = 1, 8
    for x = 1, 8
      Oth.plateau[y][x] = c1
  k = 0
  for y = 1, 8
    for x = 1, 8
      if k < nb1
        Oth.plateau[y][x] = c2
        k += 1
  true

-- 33 blancs (1) / 31 noirs (2) -> 1-0 ; 31/33 -> 0-1 ; 32/32 -> 1/2-1/2.
push helpers.runTest "othello : resultat_partie — blancs plus nombreux (1-0)", ->
  remplir 2, 1, 33
  helpers.assertTrue (select 2, Oth\coup_possible!), "plateau plein = finie"
  helpers.assertEqual def.resultat_partie!, "1-0"

push helpers.runTest "othello : resultat_partie — noirs plus nombreux (0-1)", ->
  remplir 1, 2, 33
  helpers.assertTrue (select 2, Oth\coup_possible!), "plateau plein = finie"
  helpers.assertEqual def.resultat_partie!, "0-1"

push helpers.runTest "othello : resultat_partie — égalité (1/2-1/2)", ->
  remplir 1, 2, 32
  helpers.assertTrue (select 2, Oth\coup_possible!), "plateau plein = finie"
  helpers.assertEqual def.resultat_partie!, "1/2-1/2"

push helpers.runTest "othello : resultat_partie — nil si la partie n'est pas finie", ->
  Oth\commencer!
  helpers.assertFalse (select 2, Oth\coup_possible!), "partie en cours"
  helpers.assertEqual def.resultat_partie!, nil, "nil tant que non finie"

os.exit 1 if not helpers.report results
print "All tests passed"