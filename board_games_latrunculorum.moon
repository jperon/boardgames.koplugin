--[[--
-- This plugin is a Latrunculorum game for two players.
-- Ancient Roman strategic war game based on piece capture.
-- @module koplugin.Latrunculorum
--]]--

Blitbuffer = require"ffi/blitbuffer"
Device = require"device"
Font = require"ui/font"
FrameContainer = require"ui/widget/container/framecontainer"
Geom = require"ui/geometry"
GestureRange = require"ui/gesturerange"
ImageWidget = require"ui/widget/imagewidget"
InputContainer = require"ui/widget/container/inputcontainer"
Size = require"ui/size"
TextBoxWidget = require"ui/widget/textboxwidget"
UIManager = require"ui/uimanager"
VerticalGroup = require"ui/widget/verticalgroup"
HorizontalGroup = require"ui/widget/horizontalgroup"
WidgetContainer = require"ui/widget/container/widgetcontainer"
TopContainer = require"ui/widget/container/topcontainer"
CenterContainer = require"ui/widget/container/centercontainer"
Button = require"ui/widget/button"
_ = require"gettext"
import floor, min from math
jeu = require"latrunculorum"
joueurs = {'blancs', 'noirs'}

Screen = Device.screen

size = 8
u = 1/size

-- Plateau widget for the game board
Plateau = with InputContainer\extend
  modal: true
  parent: nil
  width: Screen\getWidth!
  height: Screen\getHeight!

  .init = =>
    return if not Device\isTouchDevice!

    jeu\charger!

    -- Ensure game is properly initialized
    unless jeu.plateau
      jeu\commencer!

    padding = Size.padding.fullscreen

    screen_h, screen_w = Screen\getHeight!, Screen\getWidth!
    vertical = screen_h > screen_w

    -- Calculate board size
    -- In portrait: board takes full width, so max size is min(screen_w, screen_h * 0.6)
    -- In landscape: board is on left, so max size is min(screen_h, screen_w * 0.6)
    if vertical
      size = min(screen_w - 2*padding, (screen_h - 100) - 2*padding)
    else
      size = min(screen_h - 2*padding, (screen_w - 200) - 2*padding)

    u = size/8
    face = Font\getFace "scfont", 24
    bb = Blitbuffer.new size, size
    bb\fill Blitbuffer.COLOR_WHITE

    -- Setup tap gesture for board
    @ges_events.Tap = {
      GestureRange\new
        ges: "tap"
        range: Geom\new
          x: 0
          y: 0
          w: screen_w
          h: screen_h
    }

    -- Close button area
    zone = Geom\new
      x: vertical and 0 or screen_w - (screen_w - size)/2
      y: vertical and (screen_h - (screen_h - size)/2) or 0
      w: vertical and size or size/2
      h: vertical and size/2 or size

    @ges_events.TapClose = {
      GestureRange\new
        ges: "tap"
        range: zone
    }

    @ges_events.Hold = {
      GestureRange\new
        ges: "hold"
        range: zone
    }

    @bb, @padding, @u = bb, padding, u
    @selected_piece = nil
    @valid_moves = {}
    @show_moves = false  -- Show valid moves (disabled by default)

    -- Main plateau display
    @plateau = ImageWidget\new image: bb

    -- Status/scores display
    @status = TextBoxWidget\new
      w: size
      :face
      text: "Latrunculorum\n"

    -- Controls: checkbox and close button
    toggle_btn = {}
    toggle_btn = Button\new
      text: "☐ Coups"
      callback: ->
        @show_moves = not @show_moves
        toggle_btn.text = @show_moves and "☑ Coups" or "☐ Coups"
        @dessinerPieces!
        UIManager\setDirty toggle_btn
        UIManager\setDirty @, -> "ui", @[1][1].dimen

    new_game_btn = Button\new
      text: "Nouveau"
      callback: ->
        jeu\commencer!
        @selected_piece = nil
        @valid_moves = {}
        @dessinerPieces!

    close_btn = Button\new
      text: "X"
      callback: -> @onTapClose!

    spacer_btn = WidgetContainer\new dimen: Geom\new(h: 0, w: @padding)

    controls = HorizontalGroup\new{
      toggle_btn
      spacer_btn
      new_game_btn
      spacer_btn
      close_btn
    }

    -- Right panel: different layout for portrait vs landscape
    right_content = {}
    if vertical
      -- Portrait: status and controls side by side
      right_content = HorizontalGroup\new{
        @status
        spacer_btn
        controls
      }
    else
      -- Landscape: controls on top, status below
      right_content = VerticalGroup\new{
        controls
        @status
      }

    right_panel = CenterContainer\new{
      dimen: Geom\new(h: screen_h, w: screen_w - size - 4*@padding)
      right_content
    }

    -- Left panel: plateau aligned to top
    left_panel = TopContainer\new{
      dimen: Geom\new(h: screen_h, w: size)
      @plateau
    }

    -- Main layout: different for portrait vs landscape
    main_layout = {}
    if vertical
      -- Portrait: stack vertically (plateau on top, controls+status below centered)
      bottom_content = VerticalGroup\new{
        controls
        @status
      }

      bottom_panel = CenterContainer\new{
        dimen: Geom\new(h: screen_h - size, w: screen_w)
        bottom_content
      }

      main_layout = VerticalGroup\new{
        TopContainer\new{
          dimen: Geom\new(h: size, w: screen_w)
          @plateau
        }
        bottom_panel
      }
    else
      -- Landscape: board on left, controls/status on right
      main_layout = HorizontalGroup\new{
        left_panel
        WidgetContainer\new dimen: Geom\new(h: 0, w: 2*@padding)
        right_panel
      }

    @[1] = FrameContainer\new {
      background: Blitbuffer.COLOR_WHITE
      WidgetContainer\new {
        dimen: Geom\new h: screen_h, w: screen_w
        main_layout
      }
    }

    @dessinerPieces!

  .dessinerPieces = =>
    @bb\fill Blitbuffer.COLOR_WHITE

    -- Draw checkerboard pattern with alternating gray squares
    dark_gray = Blitbuffer.COLOR_DARK_GRAY
    light_gray = Blitbuffer.COLOR_GRAY

    square_color = nil
    for y = 1, 8
      for x = 1, 8
        -- Alternate colors in checkerboard pattern
        if (x + y) % 2 == 0
          square_color = dark_gray
        else
          square_color = light_gray

        @bb\paintRect floor((x-1)*@u), floor((y-1)*@u), floor(@u), floor(@u), square_color

    -- Draw grid lines
    for i = 0, 8
      -- Horizontal lines
      @bb\paintRect 0, floor(i*@u), floor(8*@u), 1, Blitbuffer.COLOR_BLACK
      -- Vertical lines
      @bb\paintRect floor(i*@u), 0, 1, floor(8*@u), Blitbuffer.COLOR_BLACK

    -- Draw pieces
    for y = 1, 8
      for x = 1, 8
        cell = jeu.plateau[y][x]
        if cell ~= 0
          -- Determine piece color: player 1 = white, player 2 = black
          -- Handle captured pieces (11 = white captured, 22 = black captured)
          is_captured = cell == 11 or cell == 22
          base_cell = is_captured and (cell % 10) or cell
          piece_color = base_cell == 1 and Blitbuffer.COLOR_BLACK or Blitbuffer.COLOR_WHITE
          outline_color = base_cell == 1 and Blitbuffer.COLOR_WHITE or Blitbuffer.COLOR_BLACK

          -- Draw circle for piece
          cx = floor((x - 0.5) * @u)
          cy = floor((y - 0.5) * @u)
          radius = floor(0.35 * @u)

          -- Draw filled circle
          @bb\paintCircle cx, cy, radius, piece_color

          -- Draw outline circle for better visibility
          @bb\paintCircle cx, cy, radius - 1, outline_color, nil

          -- Draw gray circle in center if piece is captured
          if is_captured
            inner_radius = floor(radius / 2)
            @bb\paintCircle cx, cy, inner_radius, Blitbuffer.COLOR_GRAY

          -- Highlight selected piece
          if @selected_piece and @selected_piece[1] == x and @selected_piece[2] == y
            @bb\paintRect floor((x-1)*@u + 2), floor((y-1)*@u + 2), floor(@u - 4), floor(@u - 4), outline_color

    -- Highlight valid moves (only if show_moves is enabled)
    if @show_moves
      for move in *@valid_moves
        if move[1] and move[2]
          @bb\paintRect floor((move[1]-1)*@u + @u/4), floor((move[2]-1)*@u + @u/4), floor(@u/2), floor(@u/2), Blitbuffer.COLOR_GRAY

    @updateStatus!
    UIManager\setDirty @, -> "ui", @[1][1].dimen
    true

  .updateStatus = =>
    current_player = joueurs[jeu.joueur]

    txt = "Latrunculorum\n"

    if jeu\is_placement_phase!
      txt ..= "Phase 1: Positio\n"
      txt ..= "Joueur courant: #{current_player}\n"
      txt ..= jeu\get_placement_status! .. "\n"
    else
      captures = jeu\scores!
      txt ..= "Phase 2: Motus\n"
      txt ..= "Blancs: #{captures[1]} captifs\n"
      txt ..= "Noirs: #{captures[2]} captifs\n"
      txt ..= "---\n"
      txt ..= "Joueur courant: #{current_player}\n"

      if jeu.jumping_piece
        txt ..= "[Sauts multiples]\n"

      game_over = jeu\game_over!
      if game_over
        txt ..= "Fin du jeu!"
      elseif not jeu\coup_possible!
        txt ..= "Pas de coups possibles!"

    @status\setText txt

  .onCloseWidget = =>
    UIManager\setDirty nil, "full"

  .onHold = =>
    jeu\commencer!
    @selected_piece = nil
    @valid_moves = {}
    @dessinerPieces!
    true

  .end_turn = =>
    -- Force end of jump sequence if one is in progress
    if jeu.jumping_piece
      jeu\end_jump_sequence!
      @selected_piece = nil
      @valid_moves = {}
      @dessinerPieces!
      return true
    false

  .onTap = (__, g) =>
    :x, :y = g.pos

    -- Convert screen coordinates to board coordinates
    bx = 1 + floor ((x - @padding) / @u)
    by = 1 + floor ((y - @padding) / @u)

    -- Bounds check
    unless bx >= 1 and bx <= 8 and by >= 1 and by <= 8
      return true

    -- Phase 1: Placement
    if jeu\is_placement_phase!
      success = jeu\placer_piece_phase1 bx, by
      if success
        jeu\sauver!
      @dessinerPieces!
      return true

    -- Phase 2: Movement and capture
    -- If in jump sequence, only allow moves from the jumping piece
    if jeu.jumping_piece
      -- Try to continue the jump sequence
      if bx == jeu.jumping_piece[1] and by == jeu.jumping_piece[2]
        -- Clicking same piece - could be to deselect (end sequence)
        @selected_piece = nil
        @valid_moves = {}
        @dessinerPieces!
        return true

      -- Try to make another jump
      success, status = jeu\placer jeu.jumping_piece[1], jeu.jumping_piece[2], bx, by

      if success
        jeu\sauver!
        if status == "jump_sequence"
          -- More jumps available
          @selected_piece = {bx, by}
          @valid_moves = jeu\get_jumps bx, by
        else
          -- Jump sequence ended
          @selected_piece = nil
          @valid_moves = {}

        game_over = jeu\game_over!
        if game_over
          nil

        @dessinerPieces!
      else
        @dessinerPieces!
      return true

    -- Normal phase 2: If no piece selected, try to select one
    unless @selected_piece
      if jeu\is_my_active_piece bx, by
        @selected_piece = {bx, by}
        @valid_moves = jeu\get_moves bx, by
        @dessinerPieces!
        return true
      return true

    -- If clicking the same piece, deselect it
    if @selected_piece[1] == bx and @selected_piece[2] == by
      @selected_piece = nil
      @valid_moves = {}
      @dessinerPieces!
      return true

    -- Try to move to selected square
    success, status = jeu\placer @selected_piece[1], @selected_piece[2], bx, by

    if success
      jeu\sauver!

      if status == "jump_sequence"
        -- More jumps available from new position
        @selected_piece = {bx, by}
        @valid_moves = jeu\get_jumps bx, by
      else
        -- Move completed
        @selected_piece = nil
        @valid_moves = {}

      game_over = jeu\game_over!
      if game_over
        nil

      @dessinerPieces!
    else
      -- Invalid move, try to select new piece
      if jeu\is_my_active_piece bx, by
        @selected_piece = {bx, by}
        @valid_moves = jeu\get_moves bx, by
      else
        @selected_piece = nil
        @valid_moves = {}
      @dessinerPieces!

    true

  .onTapClose = =>
    jeu\sauver!
    UIManager\close @

  .onShow = =>
    UIManager\setDirty @, -> "ui", @[1][1].dimen
    true

-- Export Plateau class for Board Games plugin
{
  :Plateau
}
