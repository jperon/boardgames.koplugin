local helpers = require("test.helpers")
local faux = require("test.faux_koreader")
package.loaded["ui/widget/container/topcontainer"] = faux.widget()
local results = { }
local push
push = function(v)
  results[#results + 1] = v
end
local COUP = 42
local COUP_UCI = "e2e4"
local faux_adv = {
  reflechir = function(self, position, rappel)
    return rappel(COUP)
  end,
  fermer = function(self)
    return true
  end,
  annuler = function(self)
    return true
  end
}
local FauxAdversaire = {
  nouveau = function(opts)
    return faux_adv
  end
}
local enregistreur
enregistreur = function(recu)
  return function(self, coup)
    recu.self = self
    recu.coup = coup
  end
end
package.loaded["adversaire"] = FauxAdversaire
package.loaded["ai_othello"] = {
  depuis_plateau = function(p, j)
    return { }
  end
}
package.loaded["bg_othello"] = {
  plateau = { },
  joueur = 1
}
local OthelloModule = require("board_games_othello")
push(helpers.runTest("othello : le rappel machine reçoit le coup (self = plateau)", function()
  local o = setmetatable({ }, {
    __index = OthelloModule.Plateau
  })
  o.config = {
    niveau = 1
  }
  o.redessiner = function() end
  local recu = { }
  o.appliquer_coup_machine = enregistreur(recu)
  o:jouer_coup_machine()
  helpers.assertEqual(recu.self, o, "self = le plateau")
  return helpers.assertEqual(recu.coup, COUP, "le coup est transmis")
end))
package.loaded["ai_checkers"] = {
  depuis_jeu = function(g)
    return { }
  end
}
local CheckersModule = require("board_games_checkers")
push(helpers.runTest("dames : le rappel machine reçoit le coup (self = plateau)", function()
  local c = setmetatable({ }, {
    __index = CheckersModule.CheckersPlugin
  })
  c.game = { }
  c.config = {
    niveau = 1,
    machine = true
  }
  c.hints_button = {
    setText = (function() end)
  }
  c.draw_board = function() end
  local recu = { }
  c.appliquer_coup_machine = enregistreur(recu)
  c:jouer_coup_machine()
  helpers.assertEqual(recu.self, c, "self = le plateau")
  return helpers.assertEqual(recu.coup, COUP, "le coup est transmis")
end))
local LatrunculorumModule = require("board_games_latrunculorum")
local Historique = require("bg_historique").Historique
push(helpers.runTest("latrunculorum : le rappel machine reçoit le coup (base -> def)", function()
  local recu = { }
  local deflatr = LatrunculorumModule.def
  local orig_controleur = deflatr.controleur
  local orig_appliquer = deflatr.appliquer_coup_machine
  deflatr.controleur = function(niveau, delai)
    return faux_adv
  end
  deflatr.appliquer_coup_machine = function(coup, position)
    recu.coup = coup
    recu.position = position
    return true
  end
  local l = setmetatable({ }, {
    __index = LatrunculorumModule.Plateau
  })
  l.def = deflatr
  l.config = {
    machine = true,
    joueur = 2,
    niveau = 1,
    delai = 0.3
  }
  l.historique = Historique.nouveau()
  l.sauver = function()
    return true
  end
  l._maj_barre = function()
    return true
  end
  l.redessiner = function()
    return true
  end
  l.tour = function()
    return true
  end
  l:jouer_coup_machine()
  helpers.assertEqual(recu.coup, COUP, "le coup est transmis au def")
  helpers.assertTrue(recu.position ~= nil, "la position est transmise")
  deflatr.controleur = orig_controleur
  deflatr.appliquer_coup_machine = orig_appliquer
end))
package.loaded["bg_echecs"] = {
  joueur = 1,
  a_promouvoir = false
}
local ChessModule = require("board_games_chess")
push(helpers.runTest("échecs : le rappel machine reçoit le coup UCI (self = plateau)", function()
  local ch = setmetatable({ }, {
    __index = ChessModule.Plateau
  })
  ch.machine = true
  ch.couleur_machine = 1
  ch.reflexion = false
  ch.coups_uci = { }
  ch.message = {
    setText = (function() end),
    dimen = { }
  }
  ch.adversaire = {
    disponible = function(self)
      return true
    end,
    reflechir = function(self, position, rappel)
      return rappel(COUP_UCI)
    end
  }
  local recu = { }
  ch.reponse_machine = enregistreur(recu)
  ch:jouer_machine()
  helpers.assertEqual(recu.self, ch, "self = le plateau")
  return helpers.assertEqual(recu.coup, COUP_UCI, "le coup UCI est transmis")
end))
if not helpers.report(results) then
  os.exit(1)
end
return print("All tests passed")
