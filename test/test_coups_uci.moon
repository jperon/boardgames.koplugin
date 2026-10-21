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

-- --- Chess960 : roques en notation « roi prend sa tour » -------------------

-- Case notée -> pièce du plateau (courante), sans passer par la sélection.
piece_a = (notation) ->
  {x, y} = pos notation
  jeu.plateau[y] and jeu.plateau[y][x]

vider = (notation) ->
  {x, y} = pos notation
  jeu.plateau[y][x] = false

push helpers.runTest "roque 960 : conversion UCI « roi prend sa tour »", ->
  -- Grand roque : roi b1, tour a1 -> b1a1.
  jeu\disposer_960 "RKBBNNQR"
  vider "c1"
  vider "d1"
  helpers.assertEqual CoupsUci.vers_uci_roque_960(jeu, piece_a("b1"), pos("a1")), "b1a1"
  -- Petit roque d'une colonne : roi f1, tour g1 -> f1g1.
  jeu\disposer_960 "NNBBQKRR"
  helpers.assertEqual CoupsUci.vers_uci_roque_960(jeu, piece_a("f1"), pos("g1")), "f1g1"
  -- Roi déjà en g1 : seule la tour bouge, UCI reste g1h1. La case f1 doit
  -- être libre (une pièce y empêcherait le roque, la tour y allant).
  jeu\disposer_960 "RNBBNQKR"
  vider "f1"
  helpers.assertEqual CoupsUci.vers_uci_roque_960(jeu, piece_a("g1"), pos("h1")), "g1h1"
  -- Un pas ordinaire du roi n'est pas un roque.
  jeu\disposer_960 "RNBBNQKR"
  vider "f1"
  helpers.assertEqual CoupsUci.vers_uci_roque_960(jeu, piece_a("g1"), pos("f1")), nil,
    "un pas ordinaire du roi n'est pas un roque"
  jeu\commencer!
  helpers.assertEqual CoupsUci.vers_uci_roque_960(jeu, piece_a("e1"), pos("g1")), nil,
    "en classique, aucun roque n'est converti"

push helpers.runTest "roque 960 : application d'un coup UCI « roi prend sa tour »", ->
  -- Grand roque : b1a1 -> roi c1, tour d1.
  jeu\disposer_960 "RKBBNNQR"
  vider "c1"
  vider "d1"
  ok, err = CoupsUci.appliquer jeu, "b1a1"
  helpers.assertTrue ok, "b1a1 doit réussir : #{err}"
  helpers.assertEqual piece_en("c1"), "R", "roi final en c1"
  helpers.assertEqual piece_en("d1"), "T", "tour finale en d1"
  helpers.assertEqual piece_en("b1"), nil, "b1 libéré"
  helpers.assertEqual piece_en("a1"), nil, "a1 libéré"
  helpers.assertEqual jeu.historique[1][1], "Rb1-a1", "historique en notation 960"
  -- Roi déjà en g1 : g1h1 ne déplace que la tour.
  jeu\disposer_960 "RNBBNQKR"
  vider "f1"
  ok, err = CoupsUci.appliquer jeu, "g1h1"
  helpers.assertTrue ok, "g1h1 doit réussir : #{err}"
  helpers.assertEqual piece_en("g1"), "R", "le roi reste en g1"
  helpers.assertEqual piece_en("f1"), "T", "la tour va en f1"
  helpers.assertEqual piece_en("h1"), nil, "h1 libéré"
  helpers.assertEqual jeu.historique[1][1], "Rg1-h1", "historique roi -> tour"
  -- Petit roque d'une colonne : roi f1, tour g1.
  jeu\disposer_960 "NNBBQKRR"
  ok, err = CoupsUci.appliquer jeu, "f1g1"
  helpers.assertTrue ok, "f1g1 doit réussir : #{err}"
  helpers.assertEqual piece_en("g1"), "R"
  helpers.assertEqual piece_en("f1"), "T"

push helpers.runTest "historique_vers_uci : partie 960, roque roi -> tour", ->
  jeu\disposer_960 "RKBBNNQR"
  vider "c1"
  vider "d1"
  ok, err = CoupsUci.appliquer jeu, "b1a1"
  helpers.assertTrue ok, "b1a1 joué (#{err})"
  ok, err = CoupsUci.appliquer jeu, "a7a6"
  helpers.assertTrue ok, "a7a6 joué (#{err})"
  helpers.assertEqual table.concat(CoupsUci.historique_vers_uci(jeu.historique), " "),
    "b1a1 a7a6", "le roque 960 garde la forme roi -> tour"
  -- Même roque joué par l'interface sur la case FINALE du roi (b1 -> c1) :
  -- l'historique du jeu normalise l'arrivée sur la tour d'origine.
  jeu\disposer_960 "RKBBNNQR"
  vider "c1"
  vider "d1"
  jeu\toucher pos "b1"
  jeu\toucher pos "c1"
  helpers.assertEqual jeu.historique[1][1], "Rb1-a1", "historique normalisé"
  helpers.assertEqual table.concat(CoupsUci.historique_vers_uci(jeu.historique), " "),
    "b1a1", "même UCI après un clic sur la case finale du roi"

push helpers.runTest "UCI_Chess960 : setoption envoyée seulement au changement", ->
  Uci = require "bg_uci"
  FauxMoteur = require "test.faux_moteur"
  m = FauxMoteur.nouveau!
  u = Uci.nouveau m
  u\demarrer!
  avant = #m.envoyees
  helpers.assertEqual u\chess960(true), true
  helpers.assertEqual #m.envoyees, avant + 1, "une commande pour activer"
  helpers.assertEqual m.envoyees[#m.envoyees], "setoption name UCI_Chess960 value true"
  helpers.assertEqual u\chess960(true), true
  helpers.assertEqual #m.envoyees, avant + 1, "aucune commande répétée"
  helpers.assertEqual u\chess960(false), false
  helpers.assertEqual m.envoyees[#m.envoyees], "setoption name UCI_Chess960 value false"
  n = #m.envoyees
  u\chess960(false)
  helpers.assertEqual #m.envoyees, n, "false n'est pas réémis"

-- Lien réel avec le contrôleur (faux transport, aucun Stockfish) : l'option
-- part AVANT `position`, avec la FEN de départ 960, et jamais `true` en
-- classique.
push helpers.runTest "UCI_Chess960 : option avant la position, activée en 960 seulement", ->
  AdversaireUci = require "adversaire_uci"
  FauxMoteur = require "test.faux_moteur"
  FauxUIManager = require "test.faux_uimanager"
  sh = "bbqnnrkr/pppppppp/8/8/8/8/PPPPPPPP/BBQNNRKR w HFhf - 0 1"

  m = FauxMoteur.nouveau!
  adv = AdversaireUci.nouveau {
    niveau: 5
    uimanager: FauxUIManager.nouveau!
    transport: m
  }
  ok, err = adv\demarrer!
  helpers.assertTrue ok, "le faux moteur démarre : #{err}"
  adv\reflechir {coups_uci: {"b1a1"}, fen: sh, chess960: true}, ->
  i_option, i_position = nil, nil
  for i = 1, #m.envoyees
    l = m.envoyees[i]
    i_option = i if l == "setoption name UCI_Chess960 value true"
    i_position = i if l == "position fen #{sh} moves b1a1"
  helpers.assertTrue i_option != nil, "option 960 envoyée"
  helpers.assertTrue i_position != nil, "position fen 960 envoyée"
  helpers.assertTrue i_option < i_position, "setoption avant position"
  adv\fermer!

  m2 = FauxMoteur.nouveau!
  adv2 = AdversaireUci.nouveau {
    niveau: 5
    uimanager: FauxUIManager.nouveau!
    transport: m2
  }
  ok, err = adv2\demarrer!
  helpers.assertTrue ok, "le faux moteur démarre : #{err}"
  adv2\reflechir {coups_uci: {"e2e4"}}, ->
  classique = false
  for l in *m2.envoyees
    helpers.assertTrue l != "setoption name UCI_Chess960 value true",
      "aucune activation 960 en classique"
    classique = true if l == "position startpos moves e2e4"
  helpers.assertTrue classique, "position startpos en classique"
  adv2\fermer!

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
