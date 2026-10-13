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


-- Le champ « affiche_coups » a disparu du format : les trois dernieres
-- lignes sont la piece active, le parcours en cours et le journal.
push helpers.runTest "export : piece active, parcours et journal en fin de fichier", ->
  d = CheckersModule.def_dames 8
  lignes = decouper d.exporter!
  helpers.assertEqual #lignes, 15, "taille + 8 rangees + 6 lignes d'etat"
  helpers.assertEqual lignes[11], "", "selection vide"
  helpers.assertEqual lignes[12], "0", "aucun vainqueur"
  helpers.assertEqual lignes[13], "", "piece active vide"
  helpers.assertEqual lignes[14], "", "parcours vide"
  d.tap 1, 6
  d.tap 2, 5
  lignes = decouper d.exporter!
  helpers.assertEqual lignes[15], concat(d.coups(), "|"), "le journal occupe la derniere ligne"

push helpers.runTest "import : un fichier d'un format antérieur (sans journal) est refuse", ->
  d = CheckersModule.def_dames 8
  lignes = decouper d.exporter!
  court = {}
  for i = 1, 14
    court[i] = lignes[i]
  helpers.assertFalse d.importer(table.concat(court, "\n")), "format incomplet refuse"
  -- Rien n'a change : la partie reste celle du depart.
  helpers.assertEqual d.exporter!, table.concat(lignes, "\n"), "etat inchange"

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
os.exit 1 if not helpers.report results
print "All tests passed"
