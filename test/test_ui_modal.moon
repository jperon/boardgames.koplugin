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
-- Deux variantes indépendantes du def (8×8 / 10×10), adoptees de la base
-- bg_plateau. Les boutons de la barre (Nouvelle partie / Reglages / etc.) et
-- le dialogue de partie communs sont verifies dans test_bg_plateau ; ici on
-- verifie ce qui est propre : des noms/titres distincts et l'extra « Capture »
-- (InfoMessage modale) qui subsiste.

Ck = require "board_games_checkers"

push helpers.runTest "dames : les deux variantes sont distinctes (nom/titre/taille)", ->
  helpers.assertEqual Ck.PlateauCheckers.def.nom, "checkers"
  helpers.assertEqual Ck.PlateauCheckers.def.colonnes, 8
  helpers.assertEqual Ck.PlateauDames.def.nom, "dames"
  helpers.assertEqual Ck.PlateauDames.def.colonnes, 10
  helpers.assertTrue Ck.PlateauDames.def.titre ~= Ck.PlateauCheckers.def.titre,
    "titres distincts"

push helpers.runTest "dames : le bouton « Capture » (extra) ouvre une InfoMessage modale", ->
  reinitialiser!
  extra_capture = Ck.PlateauDames.def.boutons_extra[2]
  helpers.assertEqual extra_capture.nom, "Capture"
  extra_capture.rappel!
  helpers.assertTrue dernieraffiche!.modal, "InfoMessage de capture modale"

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