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
  c.plateau = {
    dimen = {
      x = 0,
      y = 0,
      w = 1,
      h = 1
    }
  }
  c.coord_w = 0
  c.coord_h = 0
  c.dialogue_a_ouvrir = true
  c.message = {
    setText = (function() end),
    dimen = { }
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
push(helpers.runTest("othello : onShow ouvre le dialogue une fois, rappel -> config transmise", function()
  local n = compte()
  local o = construire_othello()
  local recu = nil
  o.demarrer_partie = function(self, cfg)
    recu = cfg
  end
  helpers.assertEqual(compte(), n, "aucun dialogue ouvert avant onShow")
  o:onShow()
  helpers.assertEqual(compte(), n + 1, "onShow ouvre le dialogue")
  local opts = Captures.dernier
  helpers.assertTrue(opts.rappel, "le dialogue fournit un rappel")
  local cfg = {
    machine = true,
    joueur = 2,
    niveau = 7
  }
  opts.rappel(cfg)
  helpers.assertEqual(recu, cfg, "demarrer_partie reçoit exactement la config")
  o:onShow()
  return helpers.assertEqual(compte(), n + 1, "onShow ne rouvre pas le dialogue (drapeau)")
end))
push(helpers.runTest("échecs : onShow ouvre le dialogue une fois, rappel -> config transmise", function()
  local n = compte()
  local c = construire_chess()
  local recu = nil
  c.appliquer_config = function(self, cfg)
    recu = cfg
  end
  helpers.assertEqual(compte(), n, "aucun dialogue ouvert avant onShow")
  c:onShow()
  helpers.assertFalse(c.dialogue_a_ouvrir, "le drapeau est consommé")
  helpers.assertEqual(compte(), n + 1, "onShow ouvre le dialogue")
  local opts = Captures.dernier
  local cfg = {
    machine = true,
    joueur = 1,
    niveau = 6
  }
  opts.rappel(cfg)
  helpers.assertEqual(recu, cfg, "appliquer_config reçoit exactement la config")
  c:onShow()
  return helpers.assertEqual(compte(), n + 1, "onShow ne rouvre pas le dialogue")
end))
push(helpers.runTest("dames : onShow ouvre le dialogue une fois, rappel -> config + frais", function()
  local n = compte()
  local c = construire_checkers()
  local recu = nil
  c.appliquer_config = function(self, cfg)
    recu = cfg
  end
  helpers.assertEqual(compte(), n, "aucun dialogue ouvert avant onShow")
  c:onShow()
  helpers.assertFalse(c.dialogue_a_ouvrir, "le drapeau est consommé")
  helpers.assertEqual(compte(), n + 1, "onShow ouvre le dialogue")
  local opts = Captures.dernier
  local cfg = {
    machine = true,
    joueur = 2,
    niveau = 4
  }
  opts.rappel(cfg)
  helpers.assertEqual(recu, cfg, "appliquer_config reçoit exactement la config")
  helpers.assertTrue(cfg.frais == true, "le rappel marque la config comme fraîche")
  c:onShow()
  return helpers.assertEqual(compte(), n + 1, "onShow ne rouvre pas le dialogue")
end))
if not helpers.report(results) then
  os.exit(1)
end
return print("All tests passed")
