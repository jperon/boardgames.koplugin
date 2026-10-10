local helpers = require("test.helpers")
local faux = require("test.faux_koreader")
local Captures = faux.DialoguePartieCaptures
local OthelloModule = require("board_games_othello")
local ChessModule = require("board_games_chess")
local CheckersModule = require("board_games_checkers")
local results = { }
local push
push = function(v)
  results[#results + 1] = v
end
local compte
compte = function()
  return #Captures.tous
end
local construire_othello
construire_othello = function()
  local o = setmetatable({ }, {
    __index = OthelloModule.Plateau
  })
  o.config = {
    machine = false,
    joueur = 1,
    niveau = 5
  }
  o[1] = {
    {
      dimen = {
        x = 0,
        y = 0,
        w = 1,
        h = 1
      }
    }
  }
  return o
end
local construire_chess
construire_chess = function()
  local c = setmetatable({ }, {
    __index = ChessModule.Plateau
  })
  c.config = {
    machine = false,
    joueur = 1,
    niveau = 5
  }
  return c
end
local construire_checkers
construire_checkers = function()
  local c = setmetatable({ }, {
    __index = CheckersModule.CheckersPlugin
  })
  c.board_size = 10
  c.dialogue_a_ouvrir = true
  return c
end
push(helpers.runTest("othello : onShow n'ouvre aucun dialogue", function()
  local n = compte()
  local o = construire_othello()
  o:onShow()
  return helpers.assertEqual(compte(), n, "onShow n'ouvre aucun dialogue")
end))
push(helpers.runTest("échecs : onShow n'ouvre aucun dialogue", function()
  local n = compte()
  local c = construire_chess()
  c:onShow()
  return helpers.assertEqual(compte(), n, "onShow n'ouvre aucun dialogue")
end))
push(helpers.runTest("dames : onShow n'ouvre aucun dialogue", function()
  local n = compte()
  local c = construire_checkers()
  c:onShow()
  return helpers.assertEqual(compte(), n, "onShow n'ouvre aucun dialogue")
end))
local trouver_bouton
trouver_bouton = function(dlg, texte)
  local _list_0 = dlg.buttons
  for _index_0 = 1, #_list_0 do
    local ligne = _list_0[_index_0]
    for _index_1 = 1, #ligne do
      local b = ligne[_index_1]
      if b.text == texte then
        return b
      end
    end
  end
  return nil
end
push(helpers.runTest("dialogue_partie : étapes modales, dernière fermée avant le rappel", function()
  local faux_ui = faux.UIManager
  faux_ui.affichages = { }
  faux_ui.fermetures = { }
  local stub_partie = package.loaded["dialogue_partie"]
  package.loaded["dialogue_partie"] = nil
  local real = require("dialogue_partie")
  local rappel_appele = false
  local recu = nil
  local ferme_avant_rappel = nil
  real.ouvrir({
    titre = "Échecs",
    machine_possible = true,
    rappel = function(cfg)
      rappel_appele = true
      recu = cfg
      local dernier = #faux_ui.fermetures
      ferme_avant_rappel = dernier > 0 and faux_ui.fermetures[dernier] == faux_ui.affichages[#faux_ui.affichages]
    end
  })
  helpers.assertEqual(#faux_ui.affichages, 1, "une fenêtre à l'étape adversaire")
  local e1 = faux_ui.affichages[1]
  helpers.assertTrue(e1.modal, "l'étape adversaire est modale")
  local mag = trouver_bouton(e1, "Contre la machine")
  helpers.assertTrue(mag, "bouton contre la machine présent")
  mag.callback()
  helpers.assertEqual(#faux_ui.affichages, 2, "une fenêtre à l'étape couleur")
  local e2 = faux_ui.affichages[2]
  helpers.assertTrue(e2.modal, "l'étape couleur est modale")
  local c = trouver_bouton(e2, "Jouer les blancs")
  c.callback()
  helpers.assertEqual(#faux_ui.affichages, 3, "une fenêtre à l'étape niveau")
  local e3 = faux_ui.affichages[3]
  helpers.assertTrue(e3.modal, "l'étape niveau est modale")
  local lv = e3.buttons[1][1]
  lv.callback()
  helpers.assertTrue(rappel_appele, "le rappel est appelé à la fin")
  helpers.assertTrue(ferme_avant_rappel, "la dernière étape est fermée AVANT le rappel")
  helpers.assertEqual(recu.machine, true, "config machine transmise")
  helpers.assertEqual(recu.joueur, 1, "config couleur transmise")
  helpers.assertEqual(recu.niveau, tonumber(lv.text), "config niveau transmise")
  package.loaded["dialogue_partie"] = stub_partie
end))
if not helpers.report(results) then
  os.exit(1)
end
return print("All tests passed")
