-- test/test_bg_checkers_sauvegarde.moon
-- Import/export des sauvegardes de Dames/Checkers. L'export contient des
-- lignes vides significatives (sélection vide, pièce active vide). L'ancien
-- découpage `[^\n]+` les supprimait, décalait les indices et faisait planter
-- l'ouverture d'une partie finie (get_piece avec y = nil).
helpers = require "test.helpers"
import concat from table
require "test.faux_koreader"

-- Double de tampon complet (le double generique de faux_koreader ne permet
-- pas de construire les sprites) : il compte les blits alpha, donee des points
-- de coup dessines par `dessiner` quand ctx.aide est actif.
BB = {}
BB.__index = BB
BB.Color8A = (...) -> {c: table.concat {..., ","}}
BB.COLOR_BLACK = 0x000000
BB.COLOR_WHITE = 0xFFFFFF
BB.COLOR_GRAY_5 = 0x202020
BB.COLOR_GRAY_9 = 0xE0E0E0
BB.new = (w, h) -> setmetatable {w: w, h: h, blits: {}}, BB
BB.fill = -> nil
BB.paintCircle = -> nil
BB.paintRect = -> nil
BB.alphablitFrom = (so, s, x, y) -> so.blits[#so.blits + 1] = {sprite: s, x: x, y: y}
package.loaded["ffi/blitbuffer"] = BB

CheckersModule = require "board_games_checkers"

-- Dessin d'une position selectionnee : nombre de points de coup affiches.
dessiner_blits = (d, aide) ->
  bb = BB.new 800, 800
  d.dessiner bb, 100, {nuit: false, orientation: false, u: 100, aide: aide}
  #bb.blits

results = {}
push = (v) -> results[#results + 1] = v

-- Même découpage que l'importeur (lignes vides conservées).
decouper = (s) ->
  [l for l in (s .. "\n")\gmatch "([^\n]*)\n"]

-- Sauvegarde 10x10 terminée (vainqueur 1), sélection vide, pièce active vide.
-- C'est exactement le fichier dames.sav qui faisait planter l'ouverture.
SAUV_10 = table.concat {
  "10"
  "0000000000"
  "0000000000"
  "0000000003"
  "1000000000"
  "0101000000"
  "1000000000"
  "0000000000"
  "0000000000"
  "0000010000"
  "0000000000"
  "2"
  ""
  "1"
  ""
  ""
  ""
  ""
}, "\n"

push helpers.runTest "import 10x10 finie (vainqueur 1) : pas d'erreur, winner 1", ->
  d = CheckersModule.def_dames 10
  helpers.assertEqual d.importer(SAUV_10), true, "import réussi"
  helpers.assertTrue d.est_finie!, "partie déclarée finie"
  lignes = decouper d.exporter!
  helpers.assertEqual lignes[14], "1", "vainqueur conservé"

push helpers.runTest "import : chaîne vide refusée", ->
  d = CheckersModule.def_dames 8
  helpers.assertFalse d.importer(""), "chaîne vide -> false"
  helpers.assertFalse d.importer(nil), "nil -> false"

push helpers.runTest "aller-retour export/import/export 8x8 (selection vide)", ->
  d = CheckersModule.def_dames 8
  s1 = d.exporter!
  helpers.assertEqual d.importer(s1), true, "import"
  helpers.assertEqual d.exporter!, s1, "export stable"

push helpers.runTest "aller-retour export/import/export 10x10 (selection vide)", ->
  d = CheckersModule.def_dames 10
  s1 = d.exporter!
  helpers.assertEqual d.importer(s1), true, "import"
  helpers.assertEqual d.exporter!, s1, "export stable"

push helpers.runTest "aller-retour avec une piece selectionnee (8x8)", ->
  d = CheckersModule.def_dames 8
  d.tap 1, 6
  s1 = d.exporter!
  lignes = decouper s1
  helpers.assertEqual lignes[11], "1,6", "selection exportée"
  helpers.assertEqual d.importer(s1), true, "import"
  helpers.assertEqual d.exporter!, s1, "export stable"


-- Le champ « affiche_coups » a disparu du format : les quatre dernieres
-- lignes sont la piece active, le parcours en cours, les cases prises et le
-- journal.
push helpers.runTest "export : piece active, parcours, prises et journal en fin de fichier", ->
  d = CheckersModule.def_dames 8
  lignes = decouper d.exporter!
  helpers.assertEqual #lignes, 16, "taille + 8 rangees + 7 lignes d'etat"
  helpers.assertEqual lignes[11], "", "selection vide"
  helpers.assertEqual lignes[12], "0", "aucun vainqueur"
  helpers.assertEqual lignes[13], "", "piece active vide"
  helpers.assertEqual lignes[14], "", "parcours vide"
  helpers.assertEqual lignes[15], "", "aucune case prise"
  helpers.assertEqual lignes[16], "", "journal vide"
  d.tap 1, 6
  d.tap 2, 5
  lignes = decouper d.exporter!
  helpers.assertEqual lignes[16], concat(d.coups(), "|"), "le journal occupe la derniere ligne"

-- Position 8x8 : le pion blanc (6,7) prend le pion NOIR (5,6), atterrit en
-- (4,5), puis prend le pion NOIR (3,4) — rafle de deux prises.
push helpers.runTest "export : les cases prises apparaissent en cours de rafle", ->
  d = CheckersModule.def_dames 8
  position = table.concat {
    "8"
    "00000000"
    "00000000"
    "00000000"
    "00200000"
    "00000000"
    "00002000"
    "00000100"
    "00000000"
    "1"
    ""
    ""
    ""
    ""
    ""
    ""
  }, "\n"
  -- `tap` renvoie FAUX pour une simple sélection (conception de la base :
  -- « vrai si l'état a changé »), VRAI pour un coup joué.
  helpers.assertEqual d.importer(position), true, "import position"
  helpers.assertEqual d.joueur_au_trait(), 1, "les blancs au trait"
  -- première prise : la pièce prise reste sur le damier pendant la rafle
  helpers.assertFalse d.tap(6, 7), "selection du pion (aucun changement d'etat)"
  helpers.assertFalse d.tap(6, 7), "re-toucher la même pièce déselectionne"
  helpers.assertFalse d.tap(6, 7), "puis reselectionne"
  helpers.assertTrue d.tap(4, 5), "première prise jouée"
  lignes = decouper d.exporter!
  helpers.assertEqual lignes[13], "4,5", "la piece active est en 4,5"
  helpers.assertEqual lignes[14], "f2 d4", "parcours en cours"
  helpers.assertEqual lignes[15], "5,6", "la case prise est listee"
  helpers.assertEqual lignes[16], "", "journal tant que la rafle n'est pas finie"
  -- fin de la rafle : la piece prise est retiree du damier
  helpers.assertTrue d.tap(2, 3), "seconde prise : rafle terminee"
  lignes = decouper d.exporter!
  helpers.assertEqual lignes[13], "", "plus de piece active"
  helpers.assertEqual lignes[14], "", "plus de parcours"
  helpers.assertEqual lignes[15], "", "plus de case prise"
  helpers.assertEqual lignes[16], "f2 d4 b6", "journal de la rafle terminee"

-- Touch-move : une fois une pièce sélectionnée, on ne peut pas en changer.
push helpers.runTest "touch-move : une piece selectionnee doit etre jouee", ->
  d = CheckersModule.def_dames 8
  -- Position initiale : le pion blanc (1,6) peut avancer en (2,5).
  helpers.assertFalse d.tap(1, 6), "selection du pion (aucun changement d'etat)"
  -- Pas de changement de pièce : le tap est ignoré (touch-move).
  helpers.assertFalse d.tap(3, 6), "pas de changement de piece (touch-move)"
  helpers.assertFalse d.tap(1, 7), "pas de changement de piece (touch-move)"
  helpers.assertFalse d.tap(1, 6), "re-toucher la même pièce deselectionne"
  helpers.assertFalse d.tap(1, 6), "puis reselectionne"
  helpers.assertTrue d.tap(2, 5), "le pion selectionne est joué"

push helpers.runTest "import : un fichier tronque (format anterieur) est refuse", ->
  d = CheckersModule.def_dames 8
  lignes = decouper d.exporter!
  helpers.assertEqual #lignes, 16, "format etendu : N + 8 lignes"
  -- Coupe AVANT la ligne des cases prises : c'est l'ancien format (N + 7),
  -- qui n'est PAS relu (une sauvegarde illisible vaut nouvelle partie).
  court = {}
  for i = 1, 15
    court[i] = lignes[i]
  helpers.assertFalse d.importer(table.concat(court, "\n")), "format anterieur refuse"
  helpers.assertEqual d.exporter!, table.concat(lignes, "\n"), "etat inchange"
  -- Coupe avant le journal : egalement refuse.
  court = {}
  for i = 1, 14
    court[i] = lignes[i]
  helpers.assertFalse d.importer(table.concat(court, "\n")), "format incomplet refuse"
  helpers.assertEqual d.exporter!, table.concat(lignes, "\n"), "etat toujours inchange"

push helpers.runTest "joueur_au_trait : expose le trait du moteur", ->
  d = CheckersModule.def_dames 8
  helpers.assertEqual d.joueur_au_trait(), 1, "les blancs au trait au depart"
  -- Position ou les NOIRS sont au trait (ligne 12 de la sauvegarde).
  d2 = CheckersModule.def_dames 10
  helpers.assertEqual d2.importer(SAUV_10), true, "import"
  helpers.assertEqual d2.joueur_au_trait(), 2, "les noirs au trait"

push helpers.runTest "aucun bouton extra « Coups » (option commune a la place)", ->
  for taille in *{8, 10}
    d = CheckersModule.def_dames taille
    noms = [b.nom for b in *d.boutons_extra]
    pas_de_coups = true
    for n in *noms
      pas_de_coups = false if n == "Coups"
    helpers.assertTrue pas_de_coups, "pas d'extra « Coups » en #{taille}x#{taille}"
    capture = false
    for n in *noms
      capture = true if n == "Capture"
    helpers.assertTrue capture, "l'extra « Capture » reste en #{taille}x#{taille}"


-- Le dessin des coups possibles suit desormais l'option commune ctx.aide
-- (plus de drapeau local ni de bouton extra « Coups »).
push helpers.runTest "dessin : les points de coup n'apparaissent que si ctx.aide", ->
  d = CheckersModule.def_dames 8
  d.tap 3, 6
  sans = dessiner_blits d, false
  avec = dessiner_blits d, true
  helpers.assertTrue sans > 0, "les pieces sont bien dessinees sans l'aide"
  helpers.assertTrue avec > sans, "les destinations s'ajoutent quand l'aide est activee"

-- ============================================================================
-- Conformité FFJD : prise majoritaire (règle de la quantité), retrait différé,
-- touch-move et nullités.
-- ============================================================================
NullesDames = require("bg_nulles_dames").NullesDames

-- Position 10x10 : le pion blanc (5,4) peut soit enchaîner 3 pions noirs
-- ((6,5),(6,7),(4,9)), soit prendre 2 dames noires ((4,5),(2,7)). La règle de
-- la quantité FFJD impose les 3 pions : une dame compte pour une pièce.
position_quantite = table.concat {
  "10"
  "0000000000"
  "0000000000"
  "0000000000"
  "0000100000"
  "0004020000"
  "0000000000"
  "0400020000"
  "0000000000"
  "0002000000"
  "0000000000"
  "1"
  ""
  ""
  ""
  ""
  ""
  ""
}, "\n"

push helpers.runTest "prise majoritaire : seules les rafles maximales sont proposees", ->
  d = CheckersModule.def_dames 10
  helpers.assertEqual d.importer(position_quantite), true, "import position"
  -- Le départ (5,4) est le seul premier coup : la rafle de 3 pions.
  d.tap 5, 4
  helpers.assertTrue d.tap(7, 6), "1re prise (f6)"
  helpers.assertTrue d.tap(5, 8), "2e prise (f4)"
  helpers.assertTrue d.tap(3, 10), "3e prise (d2)"
  -- 10x10 : 1 + 10 lignes de plateau, puis trait(12), sélection(13),
  -- vainqueur(14), pièce active(15), parcours(16), prises(17), journal(18).
  lignes = decouper d.exporter!
  helpers.assertEqual lignes[15], "", "rafle terminee"
  helpers.assertEqual lignes[16], "", "parcours vide"
  helpers.assertEqual lignes[17], "", "aucune case prise"
  helpers.assertEqual lignes[18], "e7 g5 e3 c1", "journal de la rafle de 3 prises"
  -- La rafle se termine sur la rangée de DÉPART des blancs (y = 10) : le pion
  -- reste pion (promotion uniquement à l'arrivée en y = 1).
  helpers.assertEqual lignes[11]\sub(3, 3), "1", "pion reste pion"

-- Promotion : un pion qui TERMINE son tour sur la dernière rangée (y = 1) est
-- couronné (code 3 = dame blanche).
push helpers.runTest "promotion : pion couronne a l arrivee sur la derniere rangee", ->
  d = CheckersModule.def_dames 10
  position = table.concat {
    "10"
    "0000000000"
    "0020000000"
    "0001000000"
    "0000000000"
    "0000000000"
    "0000000000"
    "0000000000"
    "0000000000"
    "0000000000"
    "0000000000"
    "1"
    ""
    ""
    ""
    ""
    ""
    ""
  }, "\n"
  helpers.assertEqual d.importer(position), true, "import position"
  helpers.assertFalse d.tap(4, 3), "selection du pion (validation)"
  helpers.assertTrue d.tap(2, 1), "prise : le pion arrive en (2,1)"
  lignes = decouper d.exporter!
  helpers.assertEqual lignes[2]\sub(2, 2), "3", "pion couronne en (2,1)"
  helpers.assertEqual lignes[18], "d8 b10", "journal du coup"

-- Position 10x10 : le pion blanc (2,8) peut prendre 1 dame noire seule, OU
-- enchaîner 2 pions noirs. La règle de la quantité impose les 2 pions.
position_quantite2 = table.concat {
  "10"
  "0000000000"
  "0000000000"
  "0000000000"
  "0000000000"
  "0000200000"
  "0000000000"
  "0020000000"
  "0100000000"
  "0040000000"
  "0000000000"
  "1"
  ""
  ""
  ""
  ""
  ""
  ""
}, "\n"

push helpers.runTest "prise majoritaire : la dame ne confère aucune priorite", ->
  d = CheckersModule.def_dames 10
  helpers.assertEqual d.importer(position_quantite2), true, "import position"
  d.tap 2, 8
  helpers.assertTrue d.tap(4, 6), "1re prise du pion (3,7)"
  helpers.assertTrue d.tap(6, 4), "2e prise du pion (5,5)"
  lignes = decouper d.exporter!
  helpers.assertEqual lignes[18], "b3 d5 f7", "rafle de 2 pions imposee malgre la dame"

-- Nulles : module pur bg_nulles_dames.
push helpers.runTest "nulle : triple repetition de la position", ->
  s = NullesDames.nouveau_suivi!
  s\ajouter "A", false, nil
  s\ajouter "B", false, nil
  s\ajouter "A", false, nil
  s\ajouter "B", false, nil
  s\ajouter "A", false, nil
  helpers.assertEqual s\nb_repetitions!, 3
  helpers.assertEqual s\raison!, "triple"

push helpers.runTest "nulle : regle des 25 coups", ->
  s = NullesDames.nouveau_suivi!
  for i = 1, 24
    s\ajouter "k#{i}", false, nil
  helpers.assertEqual s\demi_coups_sans_prise!, 24
  helpers.assertFalse s\regle_des_25_coups!, "pas encore 25"
  s\ajouter "k25", false, nil
  helpers.assertEqual s\demi_coups_sans_prise!, 25
  helpers.assertTrue s\regle_des_25_coups!, "25 coups atteints"
  helpers.assertEqual s\raison!, "25coups"
  -- Une prise ou un coup de pion remet le compteur à zéro.
  s\ajouter "prise", true, nil
  helpers.assertEqual s\demi_coups_sans_prise!, 0
  helpers.assertEqual s\raison!, nil

push helpers.runTest "nulle : finales de dames", ->
  egal = (b, n, attendu) ->
    r = NullesDames.finale_de_dames {blancs: b, noirs: n}
    helpers.assertEqual r, attendu, "#{b.dames}D+#{b.pions}P vs #{n.dames}D+#{n.pions}P"
  egal {dames: 1, pions: 0}, {dames: 1, pions: 0}, "immediate"
  egal {dames: 2, pions: 0}, {dames: 1, pions: 0}, "immediate"
  egal {dames: 1, pions: 0}, {dames: 2, pions: 0}, "immediate"
  egal {dames: 3, pions: 0}, {dames: 1, pions: 0}, "compte"
  egal {dames: 2, pions: 1}, {dames: 1, pions: 0}, "compte"
  egal {dames: 1, pions: 2}, {dames: 1, pions: 0}, "compte"
  egal {dames: 1, pions: 1}, {dames: 1, pions: 0}, nil
  egal {dames: 4, pions: 0}, {dames: 1, pions: 0}, nil

push helpers.runTest "nulle : finale compte 16 coups par camp", ->
  s = NullesDames.nouveau_suivi!
  s\ajouter "Z", true, "compte"
  for i = 1, 31
    s\ajouter "Z#{i}", true, "compte"
  helpers.assertEqual s\demi_coups_finale!, 32
  helpers.assertEqual s\raison!, "finale"
  s2 = NullesDames.nouveau_suivi!
  s2\ajouter "Z", true, "compte"
  for i = 1, 30
    s2\ajouter "Z#{i}", true, "compte"
  helpers.assertEqual s2\demi_coups_finale!, 31
  helpers.assertEqual s2\raison!, nil

-- Le def intègre la nullité : une partie perdue n'est jamais transformée en
-- nulle (la défaite prime).
push helpers.runTest "nulle : est_finie/resultat_partie suivent jeu.nulle", ->
  d = CheckersModule.def_dames 10
  position = table.concat {
    "10"
    "0000000000"
    "0000000000"
    "0000000000"
    "0000000000"
    "0000000000"
    "0000000000"
    "0000300000"
    "0000000000"
    "0000004000"
    "0000000000"
    "0"
    ""
    "0"
    ""
    ""
    ""
    ""
  }, "\n"
  helpers.assertEqual d.importer(position), true, "import"
  -- Fin par gain (winner = 1) : le résultat reste 1-0, jamais 1/2-1/2.
  helpers.assertTrue d.est_finie!, "partie finie"
  helpers.assertEqual d.resultat_partie!, "1-0", "victoire conservee"

os.exit 1 if not helpers.report results
print "All tests passed"

