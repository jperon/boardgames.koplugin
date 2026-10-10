-- main.moon
Blitbuffer = require "ffi/blitbuffer"
Device = require "device"
UIManager = require "ui/uimanager"
WidgetContainer = require "ui/widget/container/widgetcontainer"
InputContainer = require "ui/widget/container/inputcontainer"
FrameContainer = require "ui/widget/container/framecontainer"
CenterContainer = require "ui/widget/container/centercontainer"
VerticalGroup = require "ui/widget/verticalgroup"
HorizontalGroup = require "ui/widget/horizontalgroup"
ImageWidget = require "ui/widget/imagewidget"
Button = require "ui/widget/button"
ButtonDialog = require "ui/widget/buttondialog"
ConfirmBox = require "ui/widget/confirmbox"
InfoMessage = require "ui/widget/infomessage"
ReaderUI = require "apps/reader/readerui"
GestureRange = require "ui/gesturerange"
DataStorage = require "datastorage"
Screen = Device.screen
Geom = require "ui/geometry"
CheckersEngine = require "bg_checkers"
ui_common = require"ui_common"
AiCheckers = require "ai_checkers"
Adversaire = require "adversaire"
dialogue_partie = require "dialogue_partie"
bg_ouverture = require "bg_ouverture"
Ouverture = bg_ouverture.Ouverture
Reglages = bg_ouverture.Reglages
CONFIG_SAV = "#{DataStorage\getDataDir!}/checkers_config.sav"
PARTIE_SAV = "#{DataStorage\getDataDir!}/checkers_game.sav"

-- Trace de journal, pcall : le module logger est absent en test pur.
dbg = (msg, ...) ->
  ok, logger = pcall require, "logger"
  logger.dbg(msg, ...) if ok and logger and logger.dbg

CheckersPlugin = InputContainer\extend {
  modal: true
  show_hints: false
  board_size: 10  -- 8 or 10
  init: =>
    @game = CheckersEngine{
      board_size: @board_size
      king_flying: @board_size == 10  -- International rules
      pawn_captures_backward: @board_size == 10  -- International rules
    }
    @load_game!
    @charger_config!
    @width = Screen\getWidth!
    @height = Screen\getHeight!

    -- Calculate cell size (reserve space for button bar)
    button_bar_height = 70
    num_squares = @board_size
    min_dim = math.min(@width, @height - button_bar_height)
    @cell_size = math.floor((min_dim - 40) / num_squares)
    @board_pixel_size = @cell_size * num_squares
    @offset_x = math.floor((@width - @board_pixel_size) / 2)
    @offset_y = math.floor((@height - button_bar_height - @board_pixel_size) / 2)

    @bb = ui_common.create_board_buffer @board_pixel_size
    @image_widget = ImageWidget\new{image: @bb}

    -- Pre-render the pieces and the hint dot once: Blitbuffer\paintCircle is
    -- pure Lua (8 FFI calls per pixel, ~21k calls for a filled disc of radius
    -- 41), so calling it on every redraw costs seconds of CPU.
    @build_sprites!

    -- Turn indicator
    @turn_bb = Blitbuffer.new(30, 30)
    @turn_widget = ImageWidget\new{image: @turn_bb}

    -- Create buttons
    @hints_button = Button\new{
      text: if @show_hints then "⊗ Coups" else "⊕ Coups"
      callback: ->
        @show_hints = not @show_hints
        @hints_button\setText if @show_hints then "⊗ Coups" else "⊕ Coups"
        @save_game!
        @draw_board!
      bordersize: 1
      padding: 5
    }

    @new_game_button = Button\new{
      text: "Nouvelle partie…"
      callback: ->
        @ouvrir_nouvelle_partie!
      bordersize: 1
      padding: 5
    }

    @screenshot_button = Button\new{
      text: "📷"
      callback: ->
        dir = DataStorage\getDataDir! .. "/screenshots"
        os.execute("mkdir -p " .. dir)
        filename = dir .. "/checkers_" .. os.date("%Y%m%d_%H%M%S") .. ".png"
        if Screen.bb\writePNG(filename)
          UIManager\show(InfoMessage\new{
            text: "Capture enregistrée:\n" .. filename
            timeout: 3
            modal: true
          })
        else
          UIManager\show(InfoMessage\new{
            text: "Erreur capture"
            timeout: 3
            modal: true
          })
      bordersize: 1
      padding: 5
    }

    @quit_button = Button\new{
      text: "✕ Quitter"
      callback: ->
        @save_game!
        UIManager\close @
        if @parent
          UIManager\close @parent
          UIManager\setDirty @parent, "ui"
      bordersize: 1
      padding: 5
    }



    -- Setup gesture events for tap handling
    @ges_events = {
      Tap: {
        GestureRange\new{
          ges: "tap"
          range: Geom\new{
            x: @offset_x
            y: @offset_y
            w: @board_pixel_size
            h: @board_pixel_size
          }
        }
      }
    }

    -- Create the main content: board + buttons
    board_widget = FrameContainer\new{
      background: Blitbuffer.COLOR_WHITE
      padding: 0
      CenterContainer\new{
        dimen: Geom\new{w: @width, h: @height - 70},
        @image_widget
      }
    }

    button_group = FrameContainer\new{
      background: Blitbuffer.COLOR_WHITE
      bordersize: 1
      padding: 5
      HorizontalGroup\new{
        @turn_widget
        @hints_button
        @new_game_button
        @screenshot_button
        @quit_button
      }
    }

    -- Assign to self[1] as VerticalGroup
    @[1] = VerticalGroup\new{
      board_widget
      button_group
    }

    @demarrer_ouverture!

  charger_config: =>
    @config = {machine: false, joueur: 1, niveau: 5}
    @machine_reflechit = false
    @adversaire = nil
    @position_ai = nil
    if f = io.open(CONFIG_SAV, "r")
      machine, joueur, niveau = (f\read!)\match "(%d+)%s+(%d+)%s+(%d+)"
      f\close!
      if machine
        @config.machine = machine == "1"
        @config.joueur = tonumber(joueur) or 1
        @config.niveau = tonumber(niveau) or 5
    @sauver_config!
    @nb_machine = @config.machine and (3 - @config.joueur) or nil

  -- Applique la configuration choisie dans le dialogue, ou reprise : appelé
  -- après l'affichage du plateau. `reset` vide le jeu (nouvelle partie).
  appliquer_config: (cfg, reset=false) =>
    cfg or= {}
    @fermer_adversaire!
    @config = {
      machine: cfg.machine and true or false
      joueur: cfg.joueur or 1
      niveau: cfg.niveau or 5
    }
    @game\reset! if reset
    @sauver_config!
    @save_game!
    @draw_board!
    @machine_tour!

  -- Nombre de coups joués : compare le plateau à une position de départ.
  coups_joues: =>
    fresh = CheckersEngine {
      board_size: @board_size
      king_flying: @board_size == 10
      pawn_captures_backward: @board_size == 10
    }
    cur, ref = @game\serialize!, fresh\serialize!
    for i = 2, @board_size + 1
      return 1 if cur[i] != ref[i]
    return 1 if cur[@board_size + 2] != ref[@board_size + 2]
    0

  -- Décide du mode d'ouverture (reprendre / nouvelle humaine) sans dialogue.
  demarrer_ouverture: =>
    existe = false
    if f = io.open PARTIE_SAV, "r"
      existe = true
      f\close!
    finie = @game.winner != nil
    defauts = Reglages.charger "checkers"
    choix = Ouverture.choisir {
      existe: existe
      finie: finie
      config: @config
      defauts: defauts
    }
    dbg "checkers : ouverture", choix.mode
    if choix.mode == "reprendre"
      @appliquer_config choix.config, false
    else
      @appliquer_config choix.config, true

  -- Ouvre le dialogue de réglages (bouton « Nouvelle partie… »).
  ouvrir_dialogue: =>
    defauts = Reglages.charger "checkers"
    plateau = @
    dialogue_partie.ouvrir {
      titre: if @board_size == 10 then "Dames (10×10)" else "Checkers (8×8)"
      machine_possible: true
      niveau: defauts.niveau or 5
      rappel: (cfg) ->
        Reglages.sauver "checkers", {niveau: cfg.niveau, joueur: cfg.joueur}
        plateau\appliquer_config cfg, true
    }

  -- Bouton « Nouvelle partie… » : confirmation si une partie est en cours.
  ouvrir_nouvelle_partie: =>
    if Ouverture.doit_confirmer {coups_joues: @coups_joues!, finie: @game.winner != nil}
      dbg "checkers : confirmation abandon"
      UIManager\show ConfirmBox\new {
        text: "Abandonner la partie en cours ?"
        ok_text: "Abandonner"
        cancel_text: "Continuer"
        modal: true
        ok_callback: -> @ouvrir_dialogue!
      }
    else
      @ouvrir_dialogue!
    true

  sauver_config: =>
    if f = io.open(CONFIG_SAV, "w")
      f\write "#{@config.machine and 1 or 0} #{@config.joueur} #{@config.niveau or 5}\n"
      f\close!

  fermer_adversaire: =>
    if @adversaire
      @adversaire\fermer!
      @adversaire = nil
    @machine_reflechit = false
    @position_ai = nil
    true

  machine_tour: =>
    return unless @config.machine
    return if @machine_reflechit
    return if @game.winner
    if @game.turn == @nb_machine
      @jouer_coup_machine!

  jouer_coup_machine: =>
    @machine_reflechit = true
    @position_ai = AiCheckers.depuis_jeu @game
    @adversaire = Adversaire.nouveau {niveau: @config.niveau}
    @adversaire\reflechir @position_ai, (coup) -> @appliquer_coup_machine coup
    @hints_button\setText("⊗ réfléchit…")
    @draw_board!

  rejouer_coup_machine: (coup) =>
    clics = @position_ai\vers_clics coup
    {dx, dy} = clics[1]
    @game\select_piece dx, dy
    for i = 2, #clics
      {mx, my} = clics[i]
      @game\move mx, my

  appliquer_coup_machine: (coup) =>
    @machine_reflechit = false
    if @adversaire
      @adversaire\fermer!
      @adversaire = nil
    if coup
      @rejouer_coup_machine coup
    @position_ai = nil
    @hints_button\setText(if @show_hints then "⊗ Coups" else "⊕ Coups")
    @save_game!
    @draw_board!
    if @game.winner
      UIManager\show(ConfirmBox\new{
        text: "Partie terminée! Vainqueur: " .. (@game.winner == 1 and "Blancs" or "Noirs"),
        ok_text: "Nouvelle partie",
        cancel_text: "Fermer",
        modal: true,
        ok_callback: ->
            @game\reset!
            @save_game!
            @draw_board!
            @machine_tour!
        cancel_callback: -> UIManager\close @
      })
    else
      @machine_tour!

  onShow: =>
    UIManager\setDirty(self, "ui")
    -- Trace des coordonnées du bouton « Nouvelle partie… », pour les parcours
    -- de fumée : le bouton n'a ses dimensions qu'après le premier refresh.
    UIManager\scheduleIn 2, ->
      b = @new_game_button
      if b and b.dimen
        dbg "checkers : bouton nouvelle partie", b.dimen.x, b.dimen.y, b.dimen.w, b.dimen.h
    true

  onClose: =>
    -- Cleanup if needed

  onCloseWidget: =>
    @fermer_adversaire!
    @ges_events = {}
    UIManager\setDirty(nil, "full")

  -- Build the alpha sprites used by draw_board. Every sprite is a TYPE_BB8A
  -- buffer, freshly calloc'ed to {a = 0, alpha = 0}: the margin around the disc
  -- is therefore transparent and does not hide the square underneath. Because
  -- the source is BB8A and the board is BB8, they must be composited with
  -- alphablitFrom (BB_alpha_blit_from) and never with blitFrom, which would
  -- walk the C blitter over mismatched formats.
  build_sprites: =>
    @piece_r = math.floor(@cell_size * 0.4)
    @hint_r = math.floor(@cell_size / 6)
    r = @piece_r
    hr = @hint_r
    -- Color8A is a {a, alpha} struct: opaque white / opaque black.
    white = Blitbuffer.Color8A(0xFF, 0xFF)
    black = Blitbuffer.Color8A(0x00, 0xFF)
    new_piece_sprite = -> Blitbuffer.new(2*r + 3, 2*r + 3, Blitbuffer.TYPE_BB8A)

    -- White man: white disc, then a black ring.
    @sprite_white_man = new_piece_sprite!
    @sprite_white_man\paintCircle(r+1, r+1, r, white)
    @sprite_white_man\paintCircle(r+1, r+1, r, black, 2)

    -- White king: same, plus a small black inner circle.
    @sprite_white_king = new_piece_sprite!
    @sprite_white_king\paintCircle(r+1, r+1, r, white)
    @sprite_white_king\paintCircle(r+1, r+1, r, black, 2)
    @sprite_white_king\paintCircle(r+1, r+1, math.floor(r/2), black, 1)

    -- Black man: black disc.
    @sprite_black_man = new_piece_sprite!
    @sprite_black_man\paintCircle(r+1, r+1, r, black)

    -- Black king: black disc, then a white inner ring.
    @sprite_black_king = new_piece_sprite!
    @sprite_black_king\paintCircle(r+1, r+1, r, black)
    @sprite_black_king\paintCircle(r+1, r+1, math.floor(r/2), white, 2)

    -- Hint dot.
    @sprite_hint = Blitbuffer.new(2*hr + 3, 2*hr + 3, Blitbuffer.TYPE_BB8A)
    @sprite_hint\paintCircle(hr+1, hr+1, hr, black)

  draw_board: =>
    @bb\fill(Blitbuffer.COLOR_WHITE)

    -- Draw turn indicator
    @turn_bb\fill(Blitbuffer.COLOR_WHITE)
    cx, cy, r = 15, 15, 12
    if @game.turn == 1 -- White
      @turn_bb\paintCircle(cx, cy, r, Blitbuffer.COLOR_WHITE)
      @turn_bb\paintCircle(cx, cy, r, Blitbuffer.COLOR_BLACK, 2)
    else -- Black
      @turn_bb\paintCircle(cx, cy, r, Blitbuffer.COLOR_BLACK)

    -- Draw squares
    for y = 1, @board_size
      for x = 1, @board_size
        if (x + y) % 2 == 1
          -- Dark square
          @bb\paintRect((x-1)*@cell_size, (y-1)*@cell_size, @cell_size, @cell_size, Blitbuffer.COLOR_GRAY_9)

    -- Highlight selected
    if @game.selected
      {sx, sy} = @game.selected
      @bb\paintRect((sx-1)*@cell_size, (sy-1)*@cell_size, @cell_size, @cell_size, Blitbuffer.COLOR_GRAY_5)

    -- Draw valid moves
    moves = @game\get_possible_moves_for_selected!
    if @show_hints
      for m in *moves
        {dx, dy} = m.dest
        cx = math.floor((dx-1)*@cell_size + @cell_size/2)
        cy = math.floor((dy-1)*@cell_size + @cell_size/2)
        @bb\alphablitFrom(@sprite_hint, cx - (@hint_r + 1), cy - (@hint_r + 1))

    -- Draw pieces
    for y = 1, @board_size
      for x = 1, @board_size
        piece = @game\get_piece(x, y)
        if piece
          cx = math.floor((x-1)*@cell_size + @cell_size/2)
          cy = math.floor((y-1)*@cell_size + @cell_size/2)

          -- if-expression, so that moonc hoists `sprite` to the top of this
          -- block: assigning it inside each branch would scope it to the branch
          sprite = if piece\is_white!
            if piece\is_king! then @sprite_white_king else @sprite_white_man
          else -- Black
            if piece\is_king! then @sprite_black_king else @sprite_black_man
          @bb\alphablitFrom(sprite, cx - (@piece_r + 1), cy - (@piece_r + 1))

    UIManager\setDirty(self, "ui")

  onTap: (arg, gesture) =>
    if gesture.pos.x < 100 and gesture.pos.y < 100
        UIManager\close(self)
        return

    -- Pendant la réflexion de la machine, ou hors tour de l'humain,
    -- la zone de plateau n'accepte pas de tap.
    return if @config.machine and (@machine_reflechit or @game.turn != @config.joueur)

    -- Handle settings button manually if needed, but FrameContainer should handle it?
    -- Actually InputContainer captures input. We need to check if we hit the button or pass it.
    -- But here we are the InputContainer.
    -- Let's check coordinates relative to board.

    x = math.ceil((gesture.pos.x - @offset_x) / @cell_size)
    y = math.ceil((gesture.pos.y - @offset_y) / @cell_size)

    if x >= 1 and x <= @board_size and y >= 1 and y <= @board_size
      -- Click on board
      if @game\select_piece(x, y)
        @save_game!
        @draw_board!
      else
        -- Try to move
        if @game\move(x, y)
          @save_game!
          @draw_board!
          if @game.winner
             UIManager\show(ConfirmBox\new{
                text: "Partie terminée! Vainqueur: " .. (@game.winner == 1 and "Blancs" or "Noirs"),
                ok_text: "Nouvelle partie",
                cancel_text: "Fermer",
                modal: true,
                ok_callback: ->
                    @game\reset!
                    @save_game!
                    @draw_board!
                    @machine_tour!
                cancel_callback: -> UIManager\close @
             })
          else
            @machine_tour!
    else
        -- Check if clicked on settings button (top right)
        if gesture.pos.x > @width - 60 and gesture.pos.y < 60
            @show_menu!

  show_menu: =>
    hints_text = if @show_hints then "Masquer les coups" else "Afficher les coups"
    buttons = {
      {
        {
          text: "Nouvelle partie",
          callback: ->
            UIManager\close(@menu_dialog)
            @save_game!
            @game\reset!
            @draw_board!
            }
        },
        {
          {
            text: hints_text,
            callback: ->
              UIManager\close(@menu_dialog)
              @show_hints = not @show_hints
              @save_game!
              @draw_board!
            }
        },
        {
          {
            text: "Règles",
            callback: ->
              UIManager\close(@menu_dialog)
              @show_rules!
          }
        },
        {
          {
            text: "Sortie",
            callback: ->
              UIManager\close(@menu_dialog)
              @save_game!
              UIManager\close @
          }
        }
    }
    @menu_dialog = ButtonDialog\new{buttons: buttons, modal: true}
    UIManager\show(@menu_dialog)


  save_game: =>
    f = io.open(DataStorage\getDataDir! .. "/checkers_game.sav", "w")
    if f
      lines = @game\serialize!
      table.insert(lines, if @show_hints then "1" else "0")
      f\write(table.concat(lines, "\n"))
      f\close!

  load_game: =>
    save_file = DataStorage\getDataDir! .. "/checkers_game.sav"
    f = io.open(save_file, "r")
    if f
      lines = [line for line in f\lines!]
      f\close!

      if #lines >= 2
        -- Load board size
        saved_board_size = tonumber(lines[1]) or 8
        @board_size = saved_board_size

        -- Recalculate game with new board size
        @game = CheckersEngine{
          board_size: @board_size
          king_flying: @board_size == 10
          pawn_captures_backward: @board_size == 10
        }

        @game\deserialize(lines)
        @show_hints = lines[@board_size + 5] == "1"

  show_rules: =>
     info = debug.getinfo(1, "S")
     plugin_dir = info.source\match("@(.*/)")
     rules_path = plugin_dir .. "Regles.md"
     ReaderUI\showReader(rules_path)
}

Checkers = with WidgetContainer\extend
  name: "checkers"
  is_doc_only: false

  .init = =>
    @ui.menu\registerToMainMenu @ if @ui and @ui.menu

  .addToMainMenu = (menu_items) =>
    menu_items.checkers =
      text: "Checkers"
      sorting_hint: "more_tools"
      callback: -> @showModeSelection!

  .showModeSelection = =>
    buttons = {
      {
        {
          text: "♟ Dames (10x10)",
          callback: ->
              UIManager\close(@mode_dialog)
              @demander_config(10)
        }
      },
      {
        {
          text: "♙ Checkers (8x8)",
          callback: ->
            UIManager\close(@mode_dialog)
            @demander_config(8)
        }
      }
    }
    @mode_dialog = ButtonDialog\new{buttons: buttons, modal: true}
    UIManager\show(@mode_dialog)
    -- Trace des coordonnées des boutons de taille, pour les parcours de fumée.
    UIManager\scheduleIn 2, ->
      t = @mode_dialog.buttontable
      for i, ligne in ipairs (t and t.buttons_layout or {})
        b = ligne[1]
        if b and b.dimen
          dbg "checkers : mode bouton", i, b.dimen.x, b.dimen.y, b.dimen.w, b.dimen.h

  .demander_config = (board_size) =>
    -- Affiche le plateau ; c'est son onShow/init qui décide de l'ouverture
    -- (reprise ou nouvelle partie humaine), sans dialogue.
    @newGame board_size

  .newGame = (board_size=10) =>
    -- Delete old save if it exists with different board size
    save_file = DataStorage\getDataDir! .. "/checkers_game.sav"
    f = io.open(save_file, "r")
    if f
      first_line = f\read("*l")
      f\close!
      saved_board_size = tonumber(first_line) or 10
      if saved_board_size != board_size
        os.remove(save_file)

    -- L'ouverture (reprise ou nouvelle partie humaine) est décidée par le
    -- plateau lui-même, depuis sa sauvegarde et le fichier de config.
    plugin = CheckersPlugin\new parent: @, board_size: board_size
    UIManager\show plugin

-- Export for Board Games plugin
CheckersModule = {
  :CheckersPlugin
  showModeSelection: (parent_plugin) =>
    checkers = Checkers\new{ui: parent_plugin.ui}
    checkers\showModeSelection!
}

CheckersModule
