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
local plateau_rithmo
plateau_rithmo = function()
  local p = setmetatable({ }, {
    __index = require("board_games_rithmomachia").Plateau
  })
  p.vsel = V.selection_depuis_config(V.defaut())
  return p
end
push(helpers.runTest("dames : menu (ButtonDialog) modal", function()
  reinitialiser()
  local Checkers = require("board_games_checkers")
  local c = setmetatable({ }, {
    __index = Checkers.CheckersPlugin
  })
  c:show_menu()
  return helpers.assertTrue(dernieraffiche().modal, "menu_dialog modale")
end))
push(helpers.runTest("dames : choix du mode (ButtonDialog) modal", function()
  reinitialiser()
  local Checkers = require("board_games_checkers")
  Checkers:showModeSelection({
    ui = { }
  })
  return helpers.assertTrue(dernieraffiche().modal, "mode_dialog modale")
end))
push(helpers.runTest("dames : fin de partie (ConfirmBox) modal", function()
  reinitialiser()
  local Checkers = require("board_games_checkers")
  local c = setmetatable({ }, {
    __index = Checkers.CheckersPlugin
  })
  c.machine_reflechit = false
  c.hints_button = {
    setText = function() end
  }
  c.save_game = function() end
  c.draw_board = function() end
  c.game = {
    winner = 1
  }
  c:appliquer_coup_machine(nil)
  local d = dernieraffiche()
  return helpers.assertTrue(d.modal, "ConfirmBox de fin de partie modale")
end))
push(helpers.runTest("rithmomachie : menu (ButtonDialog) modal", function()
  reinitialiser()
  local p = plateau_rithmo()
  p:show_menu()
  return helpers.assertTrue(dernieraffiche().modal, "menu_dialog modale")
end))
push(helpers.runTest("rithmomachie : écran de victoires (ButtonDialog) modal", function()
  reinitialiser()
  local p = plateau_rithmo()
  p:afficher_victoires()
  return helpers.assertTrue(dernieraffiche().modal, "dialogue_victoires modal")
end))
push(helpers.runTest("rithmomachie : réintroduction (ButtonDialog) modal", function()
  reinitialiser()
  local ai = Moteur.vide()
  ai:donner_reserve(Moteur.BLANC, "rond", 5)
  ai.trait = Moteur.BLANC
  local p = plateau_rithmo()
  p.jeu = ai
  p.machine = false
  p.couleur_humain = Moteur.BLANC
  p:mode_reintroduction()
  return helpers.assertTrue(dernieraffiche().modal, "dialogue_reserve modal")
end))
push(helpers.runTest("rithmomachie : choix ambigu (ButtonDialog) modal", function()
  reinitialiser()
  local p = plateau_rithmo()
  p:choisir_coup({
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
  local p = plateau_rithmo()
  p:regler_param("bonis", "seuil")
  return helpers.assertTrue(dernieraffiche().modal, "InputDialog de réglage modale")
end))
if not helpers.report(Results) then
  os.exit(1)
end
return print("All tests passed")
