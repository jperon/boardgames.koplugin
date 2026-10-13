-- test/test_f5.moon
-- Suite de coups `f5d6c3…` de l'othello (Lot 2, tâche 14) : module pur `bg_f5`
-- (aller-retour, casse, blancs, nom hors plateau) et crochets du `def` de
-- l'othello (`formats_echange`, `convertir_export`, `convertir_import`), ce
-- dernier verifiant la legalite par rejeu sur une copie de la partie en cours
-- (l'import ne doit jamais modifier la partie en cours).

helpers = require "test.helpers"
faux = require "test.faux_koreader"

F5 = require "bg_f5"
Oth = require "bg_othello"
Notation = require "bg_notation"
Partie = require "bg_partie"
def = require("board_games_othello").def

results = {}
push = (v) -> results[#results + 1] = v

os.execute "mkdir -p tests/tmp"

-- Partie deterministe de 59 coups (meme fixture que test_journal_othello) :
-- apres le coup 59 ce sont les BLANCS qui doivent passer, donc un passage est
-- necessaire pour la suite.
PARTIE_AVEC_PASSAGE = {"c4","c5","e6","f5","g4","f7","g8","g5","b5","e7",
  "d7","c3","c2","e3","d3","b6","f3","b4","a4","g3","h5","g6","b7","b3","g2",
  "e2","g7","d1","f6","a7","f2","a5","c1","f1","a6","c7","a8","h7","f8","g1",
  "f4","d2","d6","b1","c8","c6","b2","b8","h3","a2","h6","d8","e1","a3","h8",
  "h4","e8","h2","h1"}

-- Position apres f5, d6, c3, verifiee coup par coup a la main :
-- f5 (noirs) retourne e5 ; les noirs occupent alors e4, e5, f5, les
-- blancs d4.
-- d6 (blancs) retourne d5 ; les blancs occupent d4, d5, d6.
-- c3 (noirs) retourne d4 par la diagonale (d4 blanc, e5 noir) ; les noirs
-- occupent c3, d4, e4, e5, f5, les blancs d5, d6. C'est ensuite aux blancs.
PLATEAU_F5_D6_C3 = table.concat {
  "00000000"
  "00000000"
  "00200000"
  "00022000"
  "00012200"
  "00010000"
  "00000000"
  "00000000"
}, "\n"

-- Partie aleatoire, trait par trait (le jeu passe lui-meme quand un camp n'a
-- rien) : renvoie la liste des cases jouees.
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

-- ===========================================================================
-- Module pur : export
-- ===========================================================================

push helpers.runTest "f5 : exporter concatene les noms de cases", ->
  helpers.assertEqual (F5.exporter {"f5","d6","c5"}), "f5d6c5"
  vide = F5.exporter {}
  helpers.assertEqual vide, "", "partie vide"
  un_seul = F5.exporter {"f5"}
  helpers.assertEqual un_seul, "f5"

-- ===========================================================================
-- Module pur : import
-- ===========================================================================

push helpers.runTest "f5 : importer la suite, en minuscules", ->
  suite = (t) -> table.concat(F5.importer(t), ",")
  helpers.assertEqual (suite "f5d6c5"), "f5,d6,c5"
  helpers.assertEqual (suite "F5D6C3"), "f5,d6,c3", "majuscules"
  vide = suite ""
  helpers.assertEqual vide, "", "texte vide -> partie vide"
  absent = F5.importer nil
  helpers.assertEqual absent, nil, "nil n'est pas une suite"

push helpers.runTest "f5 : importer ignore espaces, tabulations et retours a la ligne", ->
  texte = "f5 d6\nc3\tE6\r\nf4  "
  lus = F5.importer texte
  helpers.assertEqual table.concat(lus, ","), "f5,d6,c3,e6,f4"

push helpers.runTest "f5 : un nom hors plateau est refuse", ->
  coups, err = F5.importer "f5z9"
  helpers.assertEqual coups, nil
  helpers.assertTrue type(err) == "string" and #err > 0, "erreur lisible : #{tostring err}"
  helpers.assertTrue (err\find "z9") ~= nil, "l'erreur cite le nom fautif (#{err})"
  hors = (t) -> F5.importer(t) == nil
  helpers.assertTrue hors "f5a9", "rangée 9 hors plateau"
  helpers.assertTrue hors "f5i1", "colonne i absente"
  helpers.assertTrue hors "f5 12", "« 12 » n'est pas un nom de case"
  helpers.assertTrue hors "f5,d6", "un séparateur inattendu est refusé"

-- ===========================================================================
-- Crochets du def : formats_echange
-- ===========================================================================

push helpers.runTest "othello : un seul format d'echange, f5, extension txt", ->
  formats = def.formats_echange!
  helpers.assertEqual #formats, 1
  helpers.assertEqual formats[1].id, "f5"
  helpers.assertEqual formats[1].extension, "txt"
  helpers.assertTrue #(formats[1].libelle) > 0

-- ===========================================================================
-- Crochets du def : export / import
-- ===========================================================================

push helpers.runTest "othello : convertir_export ecrit la suite de la partie", ->
  partie = Partie.nouvelle {jeu: "othello", coups: {"f5","d6","c5"}}
  helpers.assertEqual def.convertir_export("f5", partie), "f5d6c5"
  helpers.assertEqual def.convertir_export("f5", Partie.nouvelle {jeu: "othello"}), ""
  texte, err = def.convertir_export "pgn", partie
  helpers.assertEqual texte, nil, "format inconnu refuse"
  helpers.assertTrue type(err) == "string" and #err > 0

push helpers.runTest "othello : convertir_import rend une partie rejouable", ->
  Oth\commencer!
  aide = def.exporter!
  partie = def.convertir_import "f5", "F5D6 C3"
  helpers.assertEqual type(partie), "table"
  helpers.assertEqual table.concat(partie.coups, ","), "f5,d6,c3"
  helpers.assertEqual partie.jeu, "othello"
  helpers.assertEqual partie.resultat, "*"
  helpers.assertEqual def.exporter!, aide, "l'import n'a pas touche la partie en cours"
  helpers.assertTrue def.rejouer partie.coups
  helpers.assertEqual table.concat(def.coups!, ","), "f5,d6,c3"
  helpers.assertEqual Oth\afficher!, PLATEAU_F5_D6_C3
  helpers.assertEqual def.noter_dernier!, "Dernier coup : noirs c3"

push helpers.runTest "othello : un coup illegal donne une erreur lisible, partie intacte", ->
  aide = def.exporter!
  partie, err = def.convertir_import "f5", "f5a1"
  helpers.assertEqual partie, nil
  helpers.assertTrue (err\find "2") ~= nil, "l'erreur situe le coup (#{err})"
  helpers.assertTrue (err\find "a1") ~= nil, "l'erreur cite la case (#{err})"
  helpers.assertEqual def.exporter!, aide, "partie en cours inchangee"
  helpers.assertEqual #def.coups!, 3, "les trois coups precedents restent"
  partie, err = def.convertir_import "f5", "z9a1"
  helpers.assertEqual partie, nil, "un nom hors plateau est refuse a l'import"
  helpers.assertTrue (err\find "z9") ~= nil, "l'erreur cite z9 (#{err})"
  texte, err = def.convertir_import "pdn", "f5"
  helpers.assertEqual texte, nil, "format inconnu refuse"
  helpers.assertTrue type(err) == "string" and #err > 0

push helpers.runTest "othello : aller-retour sur la partie comportant un passage", ->
  helpers.assertTrue def.rejouer PARTIE_AVEC_PASSAGE
  helpers.assertFalse Oth\coup_possible!, "les blancs doivent passer"
  helpers.assertEqual Oth\passer!, 2
  plateau_attendu = Oth\afficher!
  texte = F5.exporter PARTIE_AVEC_PASSAGE
  helpers.assertEqual #texte, 2 * 59, "deux caracteres par coup"
  aide = def.exporter!
  partie, err = def.convertir_import "f5", texte
  helpers.assertTrue partie ~= nil, "import : #{tostring err}"
  helpers.assertEqual #partie.coups, 59
  helpers.assertEqual table.concat(partie.coups, ","), table.concat PARTIE_AVEC_PASSAGE, ","
  helpers.assertEqual def.exporter!, aide, "l'import n'a pas touche la partie en cours"
  -- Rejeu de la suite importee : meme position, et le passage est de nouveau
  -- necessaire (il ne laisse pas de trace dans le journal).
  helpers.assertTrue def.rejouer partie.coups
  helpers.assertEqual Oth\afficher!, plateau_attendu
  helpers.assertFalse Oth\coup_possible!, "les blancs repassent"
  helpers.assertEqual Oth\passer!, 2
  helpers.assertEqual #def.coups!, 59, "le passage n'est pas un coup"

-- ===========================================================================
-- Aller-retour sur des parties jouees par le moteur (graine fixe)
-- ===========================================================================

push helpers.runTest "othello : dix parties aleatoires font un aller-retour exact", ->
  for graine = 20261013, 20261022
    liste = partie_aleatoire graine, 64
    helpers.assertTrue #liste >= 20, "partie serieuse (#{graine} : #{#liste} coups)"
    plateau_attendu = Oth\afficher!
    suite = F5.exporter liste
    partie = def.convertir_import "f5", suite
    helpers.assertTrue partie ~= nil, "import (#{graine})"
    attendu = table.concat liste, ","
    obtenu = table.concat(partie.coups, ",")
    helpers.assertEqual obtenu, attendu, "aller-retour exact (#{graine})"
    helpers.assertTrue def.rejouer partie.coups
    helpers.assertEqual Oth\afficher!, plateau_attendu, "rejeu identique (#{graine})"

os.exit 1 if not helpers.report results
print "All tests passed"