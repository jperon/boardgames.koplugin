--
-- Board Games Consolidation Plugin
-- This plugin consolidates multiple board games into a single "Board Games" menu.
-- Includes: Chess, Checkers, Othello, Rithmomachia, Latrunculorum, Go and Traversal.
--
-- @module koplugin.BoardGames
--

Dispatcher = require"dispatcher"
UIManager = require"ui/uimanager"
WidgetContainer = require"ui/widget/container/widgetcontainer"
_ = require"gettext"

BoardGames = with WidgetContainer\extend{
    name: "board_games"
    is_doc_only: false
  }

  .init = =>
    @ui.menu\registerToMainMenu @
    @onDispatcherRegisterActions!

  .onDispatcherRegisterActions = =>
    Dispatcher\registerAction("chess_show", {
      category: "none",
      event: "ChessShow",
      title: _"Show Chess",
      general: true,
    })
    Dispatcher\registerAction("chess960_show", {
      category: "none",
      event: "Chess960Show",
      title: _("Show Chess 960"),
      general: true,
    })
    Dispatcher\registerAction("checkers_show", {
      category: "none",
      event: "CheckersShow",
      title: _"Show Checkers",
      general: true,
    })
    Dispatcher\registerAction("dames_show", {
      category: "none",
      event: "DamesShow",
      title: _"Show Dames",
      general: true,
    })
    Dispatcher\registerAction("othello_show", {
      category: "none",
      event: "OthelloShow",
      title: _"Show Othello",
      general: true,
    })
    Dispatcher\registerAction("rithmomachia_show", {
      category: "none",
      event: "RithmomachiaShow",
      title: _("Show Rithmomachia"),
      general: true,
    })
    Dispatcher\registerAction("latrunculorum_show", {
      category: "none",
      event: "LatrunculorumShow",
      title: _("Show Latrunculorum"),
      general: true,
    })
    Dispatcher\registerAction("go_show", {
      category: "none",
      event: "GoShow",
      title: _("Show Go"),
      general: true,
    })
    Dispatcher\registerAction("traversal_show", {
      category: "none",
      event: "TraversalShow",
      title: _("Show Traversal"),
      general: true,
    })

  .addToMainMenu = (menu_items) =>
    menu_items.board_games = {
      text: _"Board Games",
      sorting_hint: "tools",
      sub_item_table: {
        {
          text: _"Chess",
          callback: -> @playChess!
        },
        {
          text: _("Chess 960"),
          callback: -> @playChess960!
        },
        {
          text: _"Checkers",
          callback: -> @playCheckers!
        },
        {
          text: _"Dames",
          callback: -> @playDames!
        },
        {
          text: _"Othello",
          callback: -> @playOthello!
        },
        {
          text: _("Rithmomachia"),
          callback: -> @playRithmomachia!
        },
        {
          text: _("Latrunculorum"),
          callback: -> @playLatrunculorum!
        },
        {
          text: _("Go"),
          callback: -> @playGo!
        },
        {
          text: _("Traversal"),
          callback: -> @playTraversal!
        },
      }
    }

  .playChess = =>
    -- Load Chess module and start game
    ChessModule = require"board_games_chess"
    chess_widget = ChessModule.Plateau\new parent: @
    UIManager\show chess_widget

  -- Chess 960 (échecs aléatoires Fischer) : MÊME module, option de widget
  -- `chess960: true`. Le mode a ses propres sauvegardes (chess960.sav) et son
  -- propre texte de règles (bg_regles « chess960 »).
  .playChess960 = =>
    ChessModule = require"board_games_chess"
    chess960_widget = ChessModule.Plateau\new {parent: @, chess960: true}
    UIManager\show chess960_widget

  .playCheckers = =>
    -- Load Checkers (8×8) module and show the board directly.
    CheckersModule = require"board_games_checkers"
    checkers_widget = CheckersModule.PlateauCheckers\new parent: @
    UIManager\show checkers_widget

  .playDames = =>
    -- Load Dames (10×10) module and show the board directly.
    CheckersModule = require"board_games_checkers"
    dames_widget = CheckersModule.PlateauDames\new parent: @
    UIManager\show dames_widget

  .playOthello = =>
    -- Load Othello module and start game
    OthelloModule = require"board_games_othello"
    othello_widget = OthelloModule.Plateau\new parent: @
    UIManager\show othello_widget

  .playRithmomachia = =>
    -- Load Rithmomachia module and start game
    RithmomachiaModule = require"board_games_rithmomachia"
    rithmomachia_widget = RithmomachiaModule.Plateau\new parent: @
    UIManager\show rithmomachia_widget

  .playLatrunculorum = =>
    -- Load Latrunculorum module and start game
    LatrunculorumModule = require"board_games_latrunculorum"
    latrunculorum_widget = LatrunculorumModule.Plateau\new parent: @
    UIManager\show latrunculorum_widget

  .playGo = =>
    -- Load Go module and start game
    GoModule = require"board_games_go"
    go_widget = GoModule.Plateau\new parent: @
    UIManager\show go_widget

  .playTraversal = =>
    TraversalModule = require"board_games_traversal"
    UIManager\show TraversalModule.Plateau\new parent: @

  .onChessShow = => @playChess!

  .onChess960Show = => @playChess960!

  .onCheckersShow = => @playCheckers!

  .onDamesShow = => @playDames!

  .onOthelloShow = => @playOthello!

  .onRithmomachiaShow = => @playRithmomachia!

  .onLatrunculorumShow = => @playLatrunculorum!

  .onGoShow = => @playGo!

  .onTraversalShow = => @playTraversal!

BoardGames
