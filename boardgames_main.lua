local Dispatcher = require("dispatcher")
local UIManager = require("ui/uimanager")
local WidgetContainer = require("ui/widget/container/widgetcontainer")
local _ = require("gettext")
local BoardGames
do
  local _with_0 = WidgetContainer:extend({
    name = "board_games",
    is_doc_only = false
  })
  _with_0.init = function(self)
    self.ui.menu:registerToMainMenu(self)
    return self:onDispatcherRegisterActions()
  end
  _with_0.onDispatcherRegisterActions = function(self)
    Dispatcher:registerAction("chess_show", {
      category = "none",
      event = "ChessShow",
      title = _("Show Chess"),
      general = true
    })
    Dispatcher:registerAction("chess960_show", {
      category = "none",
      event = "Chess960Show",
      title = _("Show Chess 960"),
      general = true
    })
    Dispatcher:registerAction("checkers_show", {
      category = "none",
      event = "CheckersShow",
      title = _("Show Checkers"),
      general = true
    })
    Dispatcher:registerAction("dames_show", {
      category = "none",
      event = "DamesShow",
      title = _("Show Dames"),
      general = true
    })
    Dispatcher:registerAction("othello_show", {
      category = "none",
      event = "OthelloShow",
      title = _("Show Othello"),
      general = true
    })
    Dispatcher:registerAction("rithmomachia_show", {
      category = "none",
      event = "RithmomachiaShow",
      title = _("Show Rithmomachia"),
      general = true
    })
    Dispatcher:registerAction("latrunculorum_show", {
      category = "none",
      event = "LatrunculorumShow",
      title = _("Show Latrunculorum"),
      general = true
    })
    Dispatcher:registerAction("go_show", {
      category = "none",
      event = "GoShow",
      title = _("Show Go"),
      general = true
    })
    return Dispatcher:registerAction("traversal_show", {
      category = "none",
      event = "TraversalShow",
      title = _("Show Traversal"),
      general = true
    })
  end
  _with_0.addToMainMenu = function(self, menu_items)
    menu_items.board_games = {
      text = _("Board Games"),
      sorting_hint = "tools",
      sub_item_table = {
        {
          text = _("Chess"),
          callback = function()
            return self:playChess()
          end
        },
        {
          text = _("Chess 960"),
          callback = function()
            return self:playChess960()
          end
        },
        {
          text = _("Checkers"),
          callback = function()
            return self:playCheckers()
          end
        },
        {
          text = _("Dames"),
          callback = function()
            return self:playDames()
          end
        },
        {
          text = _("Othello"),
          callback = function()
            return self:playOthello()
          end
        },
        {
          text = _("Rithmomachia"),
          callback = function()
            return self:playRithmomachia()
          end
        },
        {
          text = _("Latrunculorum"),
          callback = function()
            return self:playLatrunculorum()
          end
        },
        {
          text = _("Go"),
          callback = function()
            return self:playGo()
          end
        },
        {
          text = _("Traversal"),
          callback = function()
            return self:playTraversal()
          end
        }
      }
    }
  end
  _with_0.playChess = function(self)
    local ChessModule = require("board_games_chess")
    local chess_widget = ChessModule.Plateau:new({
      parent = self
    })
    return UIManager:show(chess_widget)
  end
  _with_0.playChess960 = function(self)
    local ChessModule = require("board_games_chess")
    local chess960_widget = ChessModule.Plateau:new({
      parent = self,
      chess960 = true
    })
    return UIManager:show(chess960_widget)
  end
  _with_0.playCheckers = function(self)
    local CheckersModule = require("board_games_checkers")
    local checkers_widget = CheckersModule.PlateauCheckers:new({
      parent = self
    })
    return UIManager:show(checkers_widget)
  end
  _with_0.playDames = function(self)
    local CheckersModule = require("board_games_checkers")
    local dames_widget = CheckersModule.PlateauDames:new({
      parent = self
    })
    return UIManager:show(dames_widget)
  end
  _with_0.playOthello = function(self)
    local OthelloModule = require("board_games_othello")
    local othello_widget = OthelloModule.Plateau:new({
      parent = self
    })
    return UIManager:show(othello_widget)
  end
  _with_0.playRithmomachia = function(self)
    local RithmomachiaModule = require("board_games_rithmomachia")
    local rithmomachia_widget = RithmomachiaModule.Plateau:new({
      parent = self
    })
    return UIManager:show(rithmomachia_widget)
  end
  _with_0.playLatrunculorum = function(self)
    local LatrunculorumModule = require("board_games_latrunculorum")
    local latrunculorum_widget = LatrunculorumModule.Plateau:new({
      parent = self
    })
    return UIManager:show(latrunculorum_widget)
  end
  _with_0.playGo = function(self)
    local GoModule = require("board_games_go")
    local go_widget = GoModule.Plateau:new({
      parent = self
    })
    return UIManager:show(go_widget)
  end
  _with_0.playTraversal = function(self)
    local TraversalModule = require("board_games_traversal")
    return UIManager:show(TraversalModule.Plateau:new({
      parent = self
    }))
  end
  _with_0.onChessShow = function(self)
    return self:playChess()
  end
  _with_0.onChess960Show = function(self)
    return self:playChess960()
  end
  _with_0.onCheckersShow = function(self)
    return self:playCheckers()
  end
  _with_0.onDamesShow = function(self)
    return self:playDames()
  end
  _with_0.onOthelloShow = function(self)
    return self:playOthello()
  end
  _with_0.onRithmomachiaShow = function(self)
    return self:playRithmomachia()
  end
  _with_0.onLatrunculorumShow = function(self)
    return self:playLatrunculorum()
  end
  _with_0.onGoShow = function(self)
    return self:playGo()
  end
  _with_0.onTraversalShow = function(self)
    return self:playTraversal()
  end
  BoardGames = _with_0
end
return BoardGames
