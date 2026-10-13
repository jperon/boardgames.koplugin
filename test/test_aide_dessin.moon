-- test/test_aide_dessin.moon
-- Option commune « afficher les mouvements possibles » (suite 2/2) : les trois
-- jeux restants dessinent leurs destinations / coups possibles UNIQUEMENT quand
-- `ctx.aide` est vrai, et exposent `joueur_au_trait` (base : bg_plateau.ctx).
--
-- Methode : un faux Blitbuffer COMPTABILISE les `paintCircle` de rayon
-- floor(u/8) (le rayon des marqueurs de coups possibles des trois jeux, choisi
-- distinct de celui des pions/dames), ce qui isole les marqueurs de tout le
-- reste du dessin sans dependre de la valeur des pixels.
--
-- Les jeux sont testes tour a tour dans ce fichier : ils partagent les memes
-- doubles KOReader (test/faux_koreader) et le meme faux Blitbuffer.
helpers = require "test.helpers"
faux = require "test.faux_koreader"

import floor from math

results = {}
push = (v) -> results[#results + 1] = v

U = 40
RAYON = floor(U / 8)

-- Faux Blitbuffer installe AVANT tout require de jeu : les modules captent la
-- table a leur chargement. On compte les disques de rayon RAYON.
compteur = {cercles: 0}
BB = {
  COLOR_BLACK: 0x000000
  COLOR_WHITE: 0xFFFFFF
  COLOR_GRAY_A: 0xAAAAAA
  COLOR_GRAY_B: 0xBBBBBB
  COLOR_GRAY_D: 0xDDDDDD
  COLOR_GRAY_E: 0xEEEEEE
  COLOR_GRAY_8: 0x888888
  new: (l, h) ->
    bb = {}
    bb.fill = ->
    bb.getWidth = -> (l or 0)
    bb.getHeight = -> (h or 0)
    bb.setRotation = ->
    bb.paintRect = ->
    bb.paintCircle = (x, y, r, c, plein) =>
      compteur.cercles += 1 if r == RAYON
    bb.alphablitFrom = ->
    bb.blitFrom = ->
    bb.free = ->
    bb
}
package.loaded["ffi/blitbuffer"] = BB
package.loaded["ui/widget/container/topcontainer"] = faux.widget!

-- Dessine et renvoie le nombre de marqueurs (cercles de rayon RAYON).
dessiner_en_compte = (def, ctx) ->
  bb = BB.new 320, 320
  compteur.cercles = 0
  def.dessiner bb, U, {nuit: false, orientation: false, u: U, aide: ctx}
  compteur.cercles

-- ===========================================================================
-- 1) Rithmomachie
-- ===========================================================================
Rith = require "board_games_rithmomachia"
MoteurRith = require "ai_rithmomachia"
B = MoteurRith.BLANC

-- Position témoin : un rond blanc en (4,4) peut bouger en (5,5) [prise] et
-- (3,3) [libre] ; une piece a l'ecran ne doit donc pas etre confondue avec un
-- marqueur.
position_temoin = ->
  Rith.S.jeu = MoteurRith.vide!
  Rith.S.jeu\placer "rond", B, 5, 3, 3
  Rith.S.jeu\placer "rond", MoteurRith.NOIR, 5, 5, 5
  Rith.S.jeu.trait = B
  Rith.S.sprite_u = nil
  Rith.S.sprites = {}
  -- `UI.selectionner` est une fonction SIMPLE (pas une methode) : appelee
  -- avec un point, sinon `S` recevrait l'argument 3 et casse l'appel.
  Rith.UI.selectionner 3, 3
  true

push helpers.runTest "rithmomachie : joueur_au_trait = trait courant", ->
  position_temoin!
  helpers.assertEqual Rith.def.joueur_au_trait!, B, "trait aux blancs"
  Rith.S.jeu.trait = MoteurRith.NOIR
  helpers.assertEqual Rith.def.joueur_au_trait!, MoteurRith.NOIR, "trait aux noirs"

-- Compte TOUS les disques du dessin (rayon u/6 pour une destination libre,
-- u/4 pour une capture) : le seul ecart entre aide false et aide true vient
-- des destinations.
cercles_par_dessin = (aide) ->
  n = 0
  bb = BB.new 320, 320
  bb.paintCircle = -> n += 1
  Rith.def.dessiner bb, U, {nuit: false, orientation: false, u: U, aide: aide}
  n

push helpers.runTest "rithmomachie : aide false -> aucune destination dessinée", ->
  position_temoin!
  helpers.assertTrue #(Rith.S.dests or {}) > 0, "des destinations existent bien"
  avec = cercles_par_dessin true
  sans = cercles_par_dessin false
  helpers.assertTrue avec > sans, "l'aide ajoute des disques (#{sans} -> #{avec})"
  -- Le seul ecart vient des destinations (une disque par destination, prise
  -- comprise) : les sprites sont construits dans LEUR tampon, pas dans celui-ci.
  helpers.assertEqual avec - sans, #Rith.S.dests, "un disque par destination"

push helpers.runTest "rithmomachie : aide false -> la selection reste soulignee", ->
  position_temoin!
  rects = 0
  bb = BB.new 320, 320
  bb.paintRect = -> rects += 1
  Rith.def.dessiner bb, U, {nuit: false, orientation: false, u: U, aide: false}
  helpers.assertTrue rects > 4, "les 4 barres de surbrillance sont dessinées"

-- `conseil_destination` (message d'erreur sur destination invalide) doit rester
-- alimente par S.dests meme quand l'aide est desactivee : le dessin ne doit pas
-- avoir vide l'etat.
-- Le dessin retourne doit montrer AUTANT de marqueurs de coups possibles :
-- c'est la rotation des points d'aide, pas leur suppression, qui change.
-- `orientation` est pris sur def.orientation (machine + Blancs), afin que ce
-- test ne puisse pas diverger du vrai contrat de la base.
push helpers.runTest "rithmomachie : l'aide est aussi dessinee quand le plateau est retourne", ->
  position_temoin!
  orien = Rith.def.orientation {machine: true, joueur: 1}
  helpers.assertTrue orien, "plateau retourne quand l'humain joue les Blancs"
  n = 0
  bb = BB.new 320, 320
  bb.paintCircle = -> n += 1
  Rith.def.dessiner bb, U, {nuit: false, orientation: orien, u: U, aide: true}
  helpers.assertEqual n, cercles_par_dessin true, "meme nombre de disques, plateau retourne"

push helpers.runTest "rithmomachie : conseil_destination intact apres un dessin sans aide", ->
  position_temoin!
  Rith.def.dessiner BB.new(320, 320), U, {nuit: false, orientation: false, u: U, aide: false}
  res = require("victoires_ui").conseil_destination Rith.S.dests or {}, 2, 2
  helpers.assertFalse res and not res.choix, "aucun coup conseille en (2,2)"

-- ===========================================================================
-- 2) Othello
-- ===========================================================================
Othello = require "board_games_othello"
Oth = require "bg_othello"

-- Position témoin : position de depart, les NOIRS jouent ; leurs coups
-- possibles sont les 4 cases autour du bloc central.
position_othello = ->
  Oth\commencer!
  true

push helpers.runTest "othello : joueur_au_trait = jeu.joueur", ->
  position_othello!
  helpers.assertEqual Othello.def.joueur_au_trait!, Oth.joueur, "trait aux noirs"
  Oth.joueur = 1
  helpers.assertEqual Othello.def.joueur_au_trait!, 1, "trait aux blancs"

push helpers.runTest "othello : aide false -> aucun marqueur de coup possible", ->
  position_othello!
  n = dessiner_en_compte Othello.def, false
  -- Les 4 pions du depart sont dessines avec un rayon .3*u, pas RAYON.
  helpers.assertEqual n, 0, "aucun point de coup possible"

push helpers.runTest "othello : aide true -> un point sur chaque coup legal", ->
  position_othello!
  n = dessiner_en_compte Othello.def, true
  attendus = 0
  for y = 1, 8
    for x = 1, 8
      attendus += 1 if Oth.plateau[y][x] == 0 and Oth\verifier_coup x, y
  helpers.assertEqual attendus, 4, "quatre coups legaux au depart (témoin du calcul)"
  helpers.assertEqual n, attendus, "un marqueur par coup legal"

-- ===========================================================================
-- 3) Echecs
-- ===========================================================================
-- Le moteur UCI est absent en test pur : on le neutralise comme dans
-- test_chess_def, sinon `plateau` (module) n'est pas resolu.
package.loaded["bg_uci"] = {localiser_binaire: -> nil, emplacements: -> {}}
package.loaded["adversaire_uci"] = {nouveau: -> {demarrer: -> nil}}
package.loaded["ui/rendertext"] = {renderUtf8Text: (->), getGlyph: -> nil}
ChessModule = require "board_games_chess"
Echecs = require "bg_echecs"

-- `creer_plateau` attend les SYMBOLES Unicode des pieces (le plateau est lu
-- par rpairs : la derniere ligne est la rangee 1, donc les blancs en bas).
LIGNES = {
  "♚        "
  "        "
  "        "
  "        "
  "        "
  "        "
  "        "
  "♘♔        "
}

-- knight a1 (case {1,8}) du camp blanc, seul joueur au trait.
plateau_test = ->
  Echecs.historique = {{}}
  Echecs\creer_plateau LIGNES
  Echecs.joueur = 1
  Echecs.piece = nil
  Echecs.depart = nil
  Echecs.prise_en_passant = nil
  Echecs.sans_verification = false
  Echecs.clics_piece = 0
  Echecs\choisir {1, 1}
  true

push helpers.runTest "echecs : joueur_au_trait = jeu.joueur", ->
  plateau_test!
  helpers.assertEqual ChessModule.def.joueur_au_trait!, 1, "trait aux blancs"
  Echecs.joueur = 2
  helpers.assertEqual ChessModule.def.joueur_au_trait!, 2, "trait aux noirs"
  Echecs.joueur = 1

push helpers.runTest "echecs : aide false -> aucun marqueur", ->
  plateau_test!
  helpers.assertTrue Echecs.piece, "une piece est selectionnee"
  n = dessiner_en_compte ChessModule.def, false
  helpers.assertEqual n, 0, "aucun point d'arrivee"

push helpers.runTest "echecs : aide true -> un point par arrivee legale du cavalier", ->
  plateau_test!
  n = dessiner_en_compte ChessModule.def, true
  -- Cavalier en a1 : b3 et c2, soit deux cases.
  attendus = 0
  for y = 1, 8
    for x = 1, 8
      if Echecs\verifier_coup {x, y}, Echecs.piece, false, false, false
        attendus += 1
  helpers.assertEqual attendus, 2, "deux arrivees legales (témoin du moteur)"
  helpers.assertEqual n, attendus, "un marqueur par arrivee legale"

push helpers.runTest "echecs : aide true mais aucune piece selectionnee -> rien", ->
  plateau_test!
  Echecs.piece = nil
  n = dessiner_en_compte ChessModule.def, true
  helpers.assertEqual n, 0, "rien sans piece selectionnee"

push helpers.runTest "echecs : le dessin ne modifie pas l'etat", ->
  plateau_test!
  avant = Echecs\afficher!
  dessiner_en_compte ChessModule.def, true
  helpers.assertEqual Echecs\afficher!, avant, "plateau inchange"
  helpers.assertEqual Echecs.joueur, 1, "trait inchange"
  helpers.assertTrue Echecs.piece, "piece toujours selectionnee"

-- ===========================================================================
-- 4) Taille des polices : compensation d'echelle (Screen:scaleBySize)
-- ===========================================================================
-- Bug : Font:getFace multiplie la taille demandée par Screen:scaleBySize. Les
-- tailles calculées à partir de u (pixels) sont donc surélevées. Le helper
-- ui_common.taille_px_vers_police compense : getFace doit recevoir une taille
-- telle que taille * scaleBySize(1) ≈ px souhaité.

-- Intercepte Font.getFace : enregistre les tailles et rend une fonction de
-- restauration renvoyant les tailles enregistrées.
intercepter_getFace = ->
  tailles = {}
  orig = package.loaded["ui/font"].getFace
  package.loaded["ui/font"].getFace = (self, name, size) ->
    tailles[#tailles + 1] = size
    {}
  ->
    package.loaded["ui/font"].getFace = orig
    tailles

-- Echecs : u = 90. Piece = max(8, floor(90*.9)) = 81 ; coord = max(6, floor(90*.14)) = 12.

push helpers.runTest "echecs : police piece echelle 1.5 (u=90) -> 54", ->
  Device = require "device"
  Screen = Device.screen
  scale_orig = Screen.scaleBySize
  Screen.scaleBySize = (_, dp) -> dp * 1.5
  restaurer_font = intercepter_getFace!
  plateau_test!
  ChessModule.def.dessiner BB.new(720, 720), 90, {nuit: false, orientation: false, u: 90, aide: false}
  tailles = restaurer_font!
  Screen.scaleBySize = scale_orig
  helpers.assertEqual tailles[1], 54, "piece : #{tailles[1]} attendu 54"

push helpers.runTest "echecs : police coordonnees echelle 1.5 (u=90) -> 8", ->
  Device = require "device"
  Screen = Device.screen
  scale_orig = Screen.scaleBySize
  Screen.scaleBySize = (_, dp) -> dp * 1.5
  restaurer_font = intercepter_getFace!
  plateau_test!
  ChessModule.def.dessiner BB.new(720, 720), 90, {nuit: false, orientation: false, u: 90, aide: false}
  tailles = restaurer_font!
  Screen.scaleBySize = scale_orig
  helpers.assertEqual tailles[2], 8, "coordonnees : #{tailles[2]} attendu 8"

push helpers.runTest "echecs : police echelle 1 (u=90) -> inchangée", ->
  Device = require "device"
  Screen = Device.screen
  scale_orig = Screen.scaleBySize
  Screen.scaleBySize = (_, dp) -> dp
  restaurer_font = intercepter_getFace!
  plateau_test!
  ChessModule.def.dessiner BB.new(720, 720), 90, {nuit: false, orientation: false, u: 90, aide: false}
  tailles = restaurer_font!
  Screen.scaleBySize = scale_orig
  helpers.assertEqual tailles[1], 81, "piece : #{tailles[1]} attendu 81"
  helpers.assertEqual tailles[2], 12, "coordonnees : #{tailles[2]} attendu 12"

-- Rithmomachie : u = 90. Valeurs = max(8, floor(90*0.28)) = 25.

push helpers.runTest "rithmomachie : police valeurs echelle 1.5 (u=90) -> 17", ->
  Device = require "device"
  Screen = Device.screen
  scale_orig = Screen.scaleBySize
  Screen.scaleBySize = (_, dp) -> dp * 1.5
  restaurer_font = intercepter_getFace!
  Rith.S.font = nil
  position_temoin!
  Rith.def.dessiner BB.new(720, 1440), 90, {nuit: false, orientation: false, u: 90, aide: false}
  tailles = restaurer_font!
  Screen.scaleBySize = scale_orig
  helpers.assertEqual #tailles, 1, "un seul getFace"
  helpers.assertEqual tailles[1], 17, "valeurs : #{tailles[1]} attendu 17"

push helpers.runTest "rithmomachie : police valeurs echelle 1 (u=90) -> 25", ->
  Device = require "device"
  Screen = Device.screen
  scale_orig = Screen.scaleBySize
  Screen.scaleBySize = (_, dp) -> dp
  restaurer_font = intercepter_getFace!
  Rith.S.font = nil
  position_temoin!
  Rith.def.dessiner BB.new(720, 1440), 90, {nuit: false, orientation: false, u: 90, aide: false}
  tailles = restaurer_font!
  Screen.scaleBySize = scale_orig
  helpers.assertEqual tailles[1], 25, "valeurs : #{tailles[1]} attendu 25"

os.exit 1 if not helpers.report results
print "All tests passed"
