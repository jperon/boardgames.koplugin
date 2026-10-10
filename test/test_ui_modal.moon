-- test/test_ui_modal.moon
-- Vérifie que chaque fenêtre ouverte depuis un plateau (ButtonDialog,
-- InputDialog, ConfirmBox, InfoMessage) est construite avec modal: true, pour
-- qu'elle passe AU-DESSUS du plateau (InputContainer modal). Le stub UIManager
-- de test/faux_koreader enregistre les widgets affichés et le stub de widget
-- conserve les champs passés au constructeur (dont modal).
helpers = require "test.helpers"
faux = require "test.faux_koreader"
V = require "victoires_ui"
Moteur = require "ai_rithmomachia"

Results = {}
push = (v) -> Results[#Results + 1] = v

dernieraffiche = -> faux.UIManager.affichages[#faux.UIManager.affichages]
reinitialiser = -> faux.UIManager.affichages = {}

plateau_rithmo = ->
  p = setmetatable({}, {__index: require("board_games_rithmomachia").Plateau})
  p.vsel = V.selection_depuis_config V.defaut!
  p

-- ===================== dames / checkers =====================

push helpers.runTest "dames : menu (ButtonDialog) modal", ->
  reinitialiser!
  Checkers = require "board_games_checkers"
  c = setmetatable({}, {__index: Checkers.CheckersPlugin})
  c\show_menu!
  helpers.assertTrue dernieraffiche!.modal, "menu_dialog modale"

push helpers.runTest "dames : choix du mode (ButtonDialog) modal", ->
  reinitialiser!
  Checkers = require "board_games_checkers"
  Checkers\showModeSelection {ui: {}}
  helpers.assertTrue dernieraffiche!.modal, "mode_dialog modale"

push helpers.runTest "dames : fin de partie (ConfirmBox) modal", ->
  reinitialiser!
  Checkers = require "board_games_checkers"
  c = setmetatable({}, {__index: Checkers.CheckersPlugin})
  c.machine_reflechit = false
  c.hints_button = {setText: ->}
  c.save_game = ->
  c.draw_board = ->
  c.game = {winner: 1}
  c\appliquer_coup_machine nil
  d = dernieraffiche!
  helpers.assertTrue d.modal, "ConfirmBox de fin de partie modale"

-- ===================== rithmomachie =====================

push helpers.runTest "rithmomachie : menu (ButtonDialog) modal", ->
  reinitialiser!
  p = plateau_rithmo!
  p\show_menu!
  helpers.assertTrue dernieraffiche!.modal, "menu_dialog modale"

push helpers.runTest "rithmomachie : écran de victoires (ButtonDialog) modal", ->
  reinitialiser!
  p = plateau_rithmo!
  p\afficher_victoires!
  helpers.assertTrue dernieraffiche!.modal, "dialogue_victoires modal"

push helpers.runTest "rithmomachie : réintroduction (ButtonDialog) modal", ->
  reinitialiser!
  ai = Moteur.vide!
  ai\donner_reserve Moteur.BLANC, "rond", 5
  ai.trait = Moteur.BLANC
  p = plateau_rithmo!
  p.jeu = ai
  p.machine = false
  p.couleur_humain = Moteur.BLANC
  p\mode_reintroduction!
  helpers.assertTrue dernieraffiche!.modal, "dialogue_reserve modal"

push helpers.runTest "rithmomachie : choix ambigu (ButtonDialog) modal", ->
  reinitialiser!
  p = plateau_rithmo!
  p\choisir_coup {{type: "mouvement", arrivee: {3, 4}, victimes: {}}}
  helpers.assertTrue dernieraffiche!.modal, "dialogue_choix modal"

push helpers.runTest "rithmomachie : réglage de paramètre (InputDialog) modal", ->
  reinitialiser!
  p = plateau_rithmo!
  p\regler_param "bonis", "seuil"
  helpers.assertTrue dernieraffiche!.modal, "InputDialog de réglage modale"

os.exit 1 if not helpers.report Results
print "All tests passed"