local helpers = require("test.helpers")
local faux = require("test.faux_koreader")
local V = require("victoires_ui")
local Moteur = require("ai_rithmomachia")
local Results = { }
local push
push = function(v)
  Results[#Results + 1] = v
end
local dernieraffiche
dernieraffiche = function()
  return faux.UIManager.affichages[#faux.UIManager.affichages]
end
local reinitialiser
reinitialiser = function()
  faux.UIManager.affichages = { }
end
local Rithmo = require("board_games_rithmomachia")
local RUI = Rithmo.UI
local Ck = require("board_games_checkers")
push(helpers.runTest("dames : les deux variantes sont distinctes (nom/titre/taille)", function()
  helpers.assertEqual(Ck.PlateauCheckers.def.nom, "checkers")
  helpers.assertEqual(Ck.PlateauCheckers.def.colonnes, 8)
  helpers.assertEqual(Ck.PlateauDames.def.nom, "dames")
  helpers.assertEqual(Ck.PlateauDames.def.colonnes, 10)
  return helpers.assertTrue(Ck.PlateauDames.def.titre ~= Ck.PlateauCheckers.def.titre, "titres distincts")
end))
push(helpers.runTest("dames : le bouton « Capture » (extra) ouvre une InfoMessage modale", function()
  reinitialiser()
  local extra_capture = Ck.PlateauDames.def.boutons_extra[1]
  helpers.assertEqual(extra_capture.nom, "Capture")
  extra_capture.rappel()
  return helpers.assertTrue(dernieraffiche().modal, "InfoMessage de capture modale")
end))
push(helpers.runTest("rithmomachie : conditions de victoire (InfoMessage) modale", function()
  reinitialiser()
  RUI.afficher_conditions()
  return helpers.assertTrue(dernieraffiche().modal, "InfoMessage des conditions modale")
end))
push(helpers.runTest("rithmomachie : écran de victoires (ButtonDialog) modal", function()
  reinitialiser()
  RUI.afficher_victoires()
  return helpers.assertTrue(dernieraffiche().modal, "dialogue_victoires modal")
end))
push(helpers.runTest("rithmomachie : réintroduction (ButtonDialog) modal", function()
  reinitialiser()
  local ai = Moteur.vide()
  ai:donner_reserve(Moteur.BLANC, "rond", 5)
  ai.trait = Moteur.BLANC
  Rithmo.S.jeu = ai
  Rithmo.S.cfg_actuel = {
    machine = false,
    joueur = Moteur.BLANC
  }
  RUI.mode_reintroduction()
  return helpers.assertTrue(dernieraffiche().modal, "dialogue_reserve modal")
end))
push(helpers.runTest("rithmomachie : choix ambigu (ButtonDialog) modal", function()
  reinitialiser()
  RUI.ouvrir_choix({
    {
      type = "mouvement",
      arrivee = {
        3,
        4
      },
      victimes = { }
    }
  })
  return helpers.assertTrue(dernieraffiche().modal, "dialogue_choix modal")
end))
push(helpers.runTest("rithmomachie : réglage de paramètre (InputDialog) modal", function()
  reinitialiser()
  Rithmo.S.vsel = V.selection_depuis_config(V.defaut())
  RUI.regler_param("bonis", "seuil")
  return helpers.assertTrue(dernieraffiche().modal, "InputDialog de réglage modale")
end))
if not helpers.report(Results) then
  os.exit(1)
end
return print("All tests passed")
