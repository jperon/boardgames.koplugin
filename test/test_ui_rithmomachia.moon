-- test/test_ui_rithmomachia.moon
-- 1) Boucle d'interface pure (sélection, destinations, capture, réserve) sur le
--    moteur ai_rithmomachia, via le module pur victoires_ui.
-- 2) Chargement du fichier d'interface board_games_rithmomachia.moon avec des
--    stubs des modules KOReader : chaque require doit résoudre et la classe
--    Plateau doit s'exporter (le fichier compile déjà via moonc dans run.sh).
-- L'interface KOReader réelle ne peut pas être lancée par un agent.
helpers = require "test.helpers"
V = require "victoires_ui"
Moteur = require "ai_rithmomachia"

results = {}
push = (v) -> results[#results + 1] = v

B, N = Moteur.BLANC, Moteur.NOIR

-- ===================== 1) boucle d'interface pure =====================

push helpers.runTest "interface pure : sélection -> destination -> capture", ->
  ai = Moteur.vide!
  ai\placer "rond", B, 5, 4, 4
  ai\placer "rond", N, 5, 4, 6
  ai.trait = B
  helpers.assertTrue V.piece_du_trait(ai, 4, 4), "la pièce blanche est bien au trait"
  dests = V.destinations ai, 4, 4
  coup = V.conseil_destination dests, 5, 5
  helpers.assertTrue coup and coup.type == "mouvement", "coup unique conseillé"
  helpers.assertEqual #coup.victimes, 1, "une victime attendue"
  ai\jouer coup
  helpers.assertFalse ai\piece(4, 6), "la victime a été retirée"
  helpers.assertEqual #ai.reserve[B], 1, "la victime entre en réserve"

push helpers.runTest "interface pure : réintroduction depuis la réserve", ->
  ai = Moteur.vide!
  ai\donner_reserve B, "rond", 5
  ai.trait = B
  map = V.retours_par_piece ai
  entry, dests = nil, nil
  for e, lst in pairs map
    entry, dests = e, lst
  helpers.assertTrue entry, "une pièce de réserve"
  d = dests[1]
  ai\jouer d.coup
  p = ai\piece d.x, d.y
  helpers.assertTrue p and p.couleur == B, "pièce réintroduite à la couleur du joueur"
  helpers.assertEqual #ai.reserve[B], 0, "la réserve se vide"

push helpers.runTest "interface pure : destination ambiguë -> liste de choix", ->
  ai = Moteur.vide!
  ai\placer_pyramide B, 3, 3, {{forme: "rond", valeur: 16}, {forme: "rond", valeur: 52}}
  ai\placer_pyramide N, 5, 5, {{forme: "rond", valeur: 16}, {forme: "carre", valeur: 36}}
  ai.trait = B
  dests = V.destinations ai, 3, 3
  res = V.conseil_destination dests, 4, 4
  helpers.assertTrue res and res.choix, "plusieurs coups -> choix"
  helpers.assertEqual #res.choix, 2, "bloc et étage"
  ai\jouer res.choix[1]
  helpers.assertTrue ai\piece(5, 5) or ai\piece(4, 4), "un des coups s'applique"

push helpers.runTest "interface pure : état sérialisé après coup", ->
  ai = Moteur.vide!
  ai\placer "rond", B, 5, 4, 4
  ai\placer "rond", N, 5, 4, 12
  ai\placer "rond", N, 3, 8, 14
  ai.trait = B
  dests = V.destinations ai, 4, 4
  ai\jouer V.conseil_destination dests, 3, 3
  b = Moteur.importer ai\exporter!
  txt = V.texte_etat b, victoires: ai.victoires
  helpers.assertTrue txt\find("Trait aux Noirs", 1, true), "trait noir après le coup"
  helpers.assertTrue txt\find("Réserve", 1, true), "réserve affichée"

-- ===================== 2) chargement de l'interface (stubs KOReader) =====================

-- Stubs minimaux. Le fichier d'interface n'utilise qu'au chargement :
-- Device.screen.getWidth/getHeight, les tables de classes (extend) et les
-- fontions fabriques (new). Le reste est paresseux.
stub_widget = ->
  new: ->
  extend: -> {}
stubs = {
  "ffi/blitbuffer": {
    COLOR_BLACK: 0, COLOR_WHITE: 1, COLOR_GRAY_A: 2, COLOR_GRAY_E: 3, COLOR_GRAY_8: 4
    new: -> {
      fill: ->
      paintRect: ->
      paintCircle: ->
      blitFrom: ->
      free: ->
      getWidth: -> 1
      getHeight: -> 1
    }
  }
  "device": {
    screen: {
      getWidth: -> 800
      getHeight: -> 1200
    }
    isTouchDevice: -> true
  }
  "dispatcher": {registerAction: ->}
  "ui/font": {getFace: -> {}}
  "ui/geometry": {new: (o) -> o or {}}
  "ui/gesturerange": {new: (o) -> o or {}}
  "ui/rendertext": {renderUtf8Text: ->}
  "ui/size": {padding: {fullscreen: 10}}
  "ui/uimanager": {show: ->, close: ->, setDirty: ->, scheduleIn: ->, unschedule: ->}
  "ui/widget/imagewidget": stub_widget!
  "ui/widget/textwidget": stub_widget!
  "ui/widget/button": stub_widget!
  "ui/widget/buttondialog": stub_widget!
  "ui/widget/verticalgroup": stub_widget!
  "ui/widget/horizontalgroup": stub_widget!
  "ui/widget/overlapgroup": stub_widget!
  "ui/widget/container/inputcontainer": stub_widget!
  "ui/widget/container/framecontainer": stub_widget!
  "ui/widget/container/centercontainer": stub_widget!
  "ui/widget/container/rightcontainer": stub_widget!
  "ui/widget/container/widgetcontainer": stub_widget!
  "gettext": (s) -> s
}

push helpers.runTest "interface : require avec stubs KOReader résout Plateau", ->
  for mod, val in pairs stubs
    package.loaded[mod] = val
  ok, mod = pcall require, "board_games_rithmomachia"
  if not ok
    error "require board_games_rithmomachia a échoué : #{mod}"
  helpers.assertTrue type(mod) == "table" and mod.Plateau != nil, "Plateau exporté"

-- ===================== rappels en fermeture (point 3) =====================

-- Un rappel stocké et appelé comme dialogue_partie le fait — `rappel(cfg)`,
-- fonction simple à un argument — doit recevoir l'argument. La forme
-- `(cfg) ->` (fermeture capturant @) est sûre ; `(cfg) =>` (flèche épaisse)
-- deviendrait `function(self, cfg)` et `rappel(cfg)` perdrait l'argument
-- réel (il serait pris pour self).
push helpers.runTest "rappel : appelé en fonction simple, l'argument est reçu", ->
  plateau = {vue: false, dernier: nil}
  -- Méthode du plateau (théoriquement `.appliquer_config = (cfg) => …` =
  -- function(self, cfg) …) appelée par un rappel en fermeture.
  plateau.appliquer_config = (self, cfg) ->
    plateau.vue = true
    plateau.dernier = cfg
  -- Équivalent de ce que l'interface produit : `(cfg) -> @appliquer_config cfg`.
  rappel = (cfg) -> plateau\appliquer_config cfg
  cfg = {machine: true, joueur: 2}
  rappel cfg
  helpers.assertTrue plateau.vue, "le rappel a été appelé"
  helpers.assertEqual plateau.dernier, cfg, "l'unique argument est transmis"

-- Garde-fou sur la SOURCE : l'interface ne doit contenir aucune flèche épaisse
-- dans un rappel / callback d'option (rappel: (cfg) =>, callback: =>), ni dans
-- le rappel machine (:reflechir …, (coup) =>), et demander_victoires doit être
-- définie. Recherches LITTÉRALES (true) pour éviter les faux positifs.
push helpers.runTest "interface : rappels en ->, méthode demander_victoires définie", ->
  f = io.open "board_games_rithmomachia.moon", "r"
  helpers.assertTrue f, "fichier d'interface présent dans le worktree"
  src = f\read "*a"
  f\close!
  helpers.assertTrue src\find("rappel: (cfg) ->", 1, true), "rappel en fermeture -> attendu"
  helpers.assertFalse src\find("rappel: (cfg) =>", 1, true), "rappel: (cfg) => interdit"
  helpers.assertFalse src\find("callback: =>", 1, true), "callback: => interdit dans les options"
  helpers.assertTrue src\find("reflechir @jeu, (coup) ->", 1, true), "rappel machine -> attendu"
  helpers.assertFalse src\find("reflechir @jeu, (coup) =>", 1, true), "rappel machine => interdit"
  helpers.assertTrue src\find("demander_victoires = =>", 1, true), "demander_victoires défini"

os.exit 1 if not helpers.report results
print "All tests passed"
