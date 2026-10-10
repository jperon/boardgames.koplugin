-- Tests du module pur coups_uci : conversion de coordonnées, coups de
-- l'historique, application d'un coup UCI à bg_echecs.moon sur des plateaux
-- minimaux construits à la main, et orientation écran/jeu.
helpers = require "test.helpers"
jeu = require "bg_echecs"
CoupsUci = require "coups_uci"
import sub, len from require ".bg_utf8"

results = {}
push = (v) -> results[#results + 1] = v

pos = (notation) ->
  fichier = notation\sub(1, 1)\byte! % 32
  rangee = tonumber notation\sub(2, 2)
  {fichier, 9 - rangee}

replace_col = (s, x, ch) ->
  sub(s, 1, x - 1) .. ch .. sub(s, x + 1, len s)

-- Prépare une partie minimale : historique vide, plateau construit à la main,
-- joueur au trait donné.
preparer = (lignes, joueur) ->
  -- Une paire vide : bg_echecs.moon insère le coup noir dans l'entrée courante
  -- (insert @historique[#@historique], coup) et exige donc qu'elle existe,
  -- même sur un plateau minimal où les blancs ne jouent pas en premier.
  jeu.historique = {{}}
  jeu\creer_plateau lignes
  jeu.joueur = joueur
  jeu.piece = nil
  jeu.depart = nil
  jeu.a_promouvoir = nil
  jeu.prise_en_passant = nil
  jeu.sans_verification = false
  true

piece_en = (notation) ->
  p = pos notation
  cellule = jeu.plateau[p[2]] and jeu.plateau[p[2]][p[1]]
  (cellule and cellule._let) or nil

-- Rois seuls : le plateau minimum pour qu'un déplacement soit légal.
rois = ->
  lignes = ["        " for i = 1, 8]
  lignes[1] = replace_col lignes[1], 8, "♔"
  lignes[8] = replace_col lignes[8], 1, "♚"
  lignes

-- --- Conversion de coordonnées -------------------------------------------

push helpers.runTest "case_depuis_uci / uci_depuis_case", ->
  helpers.assertEqual CoupsUci.case_depuis_uci("e2")[1], 5
  helpers.assertEqual CoupsUci.case_depuis_uci("e2")[2], 7
  helpers.assertEqual CoupsUci.case_depuis_uci("a8")[1], 1
  helpers.assertEqual CoupsUci.case_depuis_uci("a8")[2], 1
  helpers.assertEqual CoupsUci.case_depuis_uci("h1")[2], 8
  helpers.assertEqual CoupsUci.uci_depuis_case({5, 7}), "e2"
  helpers.assertEqual CoupsUci.uci_depuis_case({1, 1}), "a8"
  helpers.assertEqual CoupsUci.uci_depuis_case({8, 8}), "h1"
  helpers.assertEqual CoupsUci.case_depuis_uci("z9"), nil
  helpers.assertEqual CoupsUci.case_depuis_uci("ee"), nil
  helpers.assertEqual CoupsUci.uci_depuis_case({0, 3}), nil

push helpers.runTest "vers_uci : coup simple, capture, roque, promotion", ->
  helpers.assertEqual CoupsUci.vers_uci({5, 7}, {5, 5}), "e2e4"
  helpers.assertEqual CoupsUci.vers_uci({5, 5}, {4, 4}), "e4d5"
  helpers.assertEqual CoupsUci.vers_uci({5, 8}, {7, 8}), "e1g1"
  helpers.assertEqual CoupsUci.vers_uci({5, 8}, {3, 8}), "e1c1"
  helpers.assertEqual CoupsUci.vers_uci({5, 2}, {5, 1}, "q"), "e7e8q"
  helpers.assertEqual CoupsUci.vers_uci({5, 2}, {5, 1}, jeu.Dame), "e7e8q"
  helpers.assertEqual CoupsUci.vers_uci({5, 2}, {5, 1}, jeu.Tour), "e7e8r"
  helpers.assertEqual CoupsUci.vers_uci({5, 2}, {5, 1}, jeu.Fou), "e7e8b"
  helpers.assertEqual CoupsUci.vers_uci({5, 2}, {5, 1}, jeu.Cavalier), "e7e8n"

push helpers.runTest "historique_vers_uci (paires et plateau)", ->
  hist = {{"Pe2-e4", "Pe7-e5"}, {"Cg1-f3", "Cb8-c6"}, {"Pe4xd5"}}
  helpers.assertEqual table.concat(CoupsUci.historique_vers_uci(hist), " "), "e2e4 e7e5 g1f3 b8c6 e4d5"
  helpers.assertEqual table.concat(CoupsUci.historique_vers_uci({"Pe2-e4", "Re1-g1"}), " "), "e2e4 e1g1"
  -- une promotion sans suffixe connue est rendue en dame
  helpers.assertEqual CoupsUci.historique_vers_uci({{"Pe7-e8"}})[1], "e7e8q"

-- --- Application de coups sur plateaux minimaux --------------------------

push helpers.runTest "application : coup simple e2e4", ->
  lignes = rois!
  lignes[2] = replace_col lignes[2], 5, "♙"
  preparer lignes, 1
  ok, err = CoupsUci.appliquer jeu, "e2e4"
  helpers.assertTrue ok, "appliquer doit réussir : #{err}"
  helpers.assertEqual piece_en("e4"), "P"
  helpers.assertEqual piece_en("e2"), nil

push helpers.runTest "application : capture e4d5", ->
  lignes = rois!
  lignes[4] = replace_col lignes[4], 5, "♙"
  lignes[5] = replace_col lignes[5], 4, "♟"
  preparer lignes, 1
  ok, err = CoupsUci.appliquer jeu, "e4d5"
  helpers.assertTrue ok, "capture doit réussir : #{err}"
  helpers.assertEqual piece_en("d5"), "P"
  helpers.assertEqual piece_en("d4"), nil

push helpers.runTest "application : petit roque blanc e1g1", ->
  lignes = rois!
  lignes[1] = replace_col lignes[1], 5, "♔"
  lignes[1] = replace_col lignes[1], 8, "♖"
  preparer lignes, 1
  ok, err = CoupsUci.appliquer jeu, "e1g1"
  helpers.assertTrue ok, "petit roque doit réussir : #{err}"
  helpers.assertEqual piece_en("g1"), "R"
  helpers.assertEqual piece_en("f1"), "T"
  helpers.assertEqual piece_en("e1"), nil

push helpers.runTest "application : grand roque noir e8c8", ->
  lignes = rois!
  lignes[8] = replace_col lignes[8], 5, "♚"
  lignes[8] = replace_col lignes[8], 1, "♜"
  preparer lignes, 2
  ok, err = CoupsUci.appliquer jeu, "e8c8"
  helpers.assertTrue ok, "grand roque noir doit réussir : #{err}"
  helpers.assertEqual piece_en("c8"), "R"
  helpers.assertEqual piece_en("d8"), "T"
  helpers.assertEqual piece_en("e8"), nil

push helpers.runTest "application : prise en passant", ->
  lignes = rois!
  lignes[5] = replace_col lignes[5], 5, "♙"  -- blanc e5
  lignes[7] = replace_col lignes[7], 4, "♟"  -- noir d7
  preparer lignes, 2
  ok, err = CoupsUci.appliquer jeu, "d7d5"
  helpers.assertTrue ok, "d7d5 doit réussir : #{err}"
  jeu.joueur = 1
  ok, err = CoupsUci.appliquer jeu, "e5d6"
  helpers.assertTrue ok, "prise en passant doit réussir : #{err}"
  helpers.assertEqual piece_en("d6"), "P"
  helpers.assertEqual piece_en("d5"), nil, "le pion noir doit disparaître"

promotion = (classe, lettre) ->
  lignes = rois!
  lignes[7] = replace_col lignes[7], 5, "♙"  -- blanc e7 (y=2, rangée 7)
  preparer lignes, 1
  ok, err = CoupsUci.appliquer jeu, "e7e8#{lettre}"
  helpers.assertTrue ok, "promotion #{lettre} doit réussir : #{err}"
  piece = jeu.plateau[pos("e8")[2]][pos("e8")[1]]
  helpers.assertTrue piece != nil, "une pièce doit apparaître en e8"
  helpers.assertEqual piece._let, classe._let, "promotion #{lettre} : mauvaise pièce"
  helpers.assertEqual piece.couleur, 1, "la pièce promue reste blanche"

push helpers.runTest "application : promotion en dame (e7e8q)", -> promotion jeu.Dame, "q"
push helpers.runTest "application : promotion en tour (e7e8r)", -> promotion jeu.Tour, "r"
push helpers.runTest "application : promotion en fou (e7e8b)", -> promotion jeu.Fou, "b"
push helpers.runTest "application : promotion en cavalier (e7e8n)", -> promotion jeu.Cavalier, "n"

push helpers.runTest "application : coup illégal refusé sans planter", ->
  lignes = rois!
  lignes[2] = replace_col lignes[2], 5, "♙"
  preparer lignes, 1
  ok, err = CoupsUci.appliquer jeu, "e2e5"
  helpers.assertFalse ok
  helpers.assertTrue err, "un message doit expliquer le refus"
  helpers.assertEqual piece_en("e2"), "P", "le pion ne doit pas bouger"

-- --- Orientation ----------------------------------------------------------

push helpers.runTest "orientation : écran <-> jeu, deux vues", ->
  helpers.assertEqual CoupsUci.ecran_vers_jeu(1, 1, false)[1], 1
  helpers.assertEqual CoupsUci.ecran_vers_jeu(1, 1, false)[2], 1
  helpers.assertEqual CoupsUci.ecran_vers_jeu(1, 1, true)[1], 8
  helpers.assertEqual CoupsUci.ecran_vers_jeu(1, 1, true)[2], 8
  helpers.assertEqual CoupsUci.ecran_vers_jeu(8, 8, true)[1], 1
  helpers.assertEqual CoupsUci.ecran_vers_jeu(8, 8, true)[2], 1
  -- l'aller-retour est l'identité dans les deux vues
  for retourne in *{false, true}
    for c = 1, 8
      for r = 1, 8
        j = CoupsUci.ecran_vers_jeu c, r, retourne
        e = CoupsUci.jeu_vers_ecran j, retourne
        helpers.assertEqual e[1], c
        helpers.assertEqual e[2], r

os.exit 1 if not helpers.report results
print "All tests passed"
