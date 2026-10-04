--[[--
-- This plugin is an Othello game for two players.

-- @module koplugin.Othello
--]]--

Blitbuffer = require"ffi/blitbuffer"
Device = require"device"
Dispatcher = require"dispatcher"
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
_ = require"gettext"
--import info from require"logger"
import floor, max, min from math
ui_common = require"ui_common"
jeu = require"othello"
joueurs = {'blancs', 'noirs'}

Screen = Device.screen

size = 8
u = 1/size

Plateau = with InputContainer\extend
  modal: true
  parent: nil
  width: Screen\getWidth!
  height: Screen\getHeight!

  black, white = Blitbuffer.COLOR_BLACK, Blitbuffer.COLOR_WHITE
  black, white = white, black if Screen.night_mode

  .init = =>
    return if not Device\isTouchDevice!
    jeu\charger!
    padding = Size.padding.fullscreen
    width, height = @width - 2*padding, @height - 2*padding
    size, max_size = min(width, height), .75*max(width, height)
    if size > max_size
      size = max_size
    u = size/8
    face = Font\getFace "scfont", 24
    bb = ui_common.create_board_buffer size
    @ges_events.Tap = {GestureRange\new ges: "tap", range: Geom\new x: padding, y: padding, w: size, h: size}
    screen_h, screen_w = Screen\getHeight!, Screen\getWidth!
    vertical = screen_h > screen_w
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

    @plateau = ImageWidget\new image: bb
    @scores = TextBoxWidget\new w: size, :face, text: "scores"
    group = vertical and VerticalGroup or HorizontalGroup
    spacer = WidgetContainer\new dimen: Geom\new(vertical and {h: 3*@padding, w: size} or {w: 3*@padding, h:size})

    @[1] = FrameContainer\new {
      background: Blitbuffer.COLOR_WHITE
      WidgetContainer\new {
        dimen: Geom\new h: screen_h, w: screen_w
        group\new{
          @plateau
          spacer
          @scores
        }
      }
    }
    @dessinerPieces!

  .dessinerPieces = =>
    @bb\fill white
    for y, ligne in ipairs jeu.plateau
      for x, cellule in ipairs ligne
        if cellule ~= 0
          @bb\paintCircle floor((x-.5)*u), floor((y-.5)*u), floor(.3*u), black, ((Screen.night_mode and cellule == 2) or (not Screen.night_mode and cellule == 1)) and 1 or nil
    bw, bh = @bb\getWidth!, @bb\getHeight!
    for i = 0, 8
      @bb\paintRect min(floor(i*u), bw-1), 0, 1, bh, black
      @bb\paintRect 0, min(floor(i*u), bh-1), bw, 1, black
    {b, n} = jeu\scores!
    coup_possible, fini = jeu\coup_possible!
    txt = ""
    if not fini
      if not coup_possible
        txt ..= "Les #{joueurs[jeu.joueur]} passent.\n"
        jeu\passer!
        coup_possible, fini = jeu\coup_possible!
    if fini
      vainqueurs = b>n and "blancs" or b<n and "noirs"
      txt ..= "#{vainqueurs and "Les #{vainqueurs} gagnent" or "Match nul"}."
    else
      txt ..= "Les #{joueurs[jeu.joueur]} jouent.\n"
    @scores\setText "#{b} blanc#{b>1 and 's' or ''}\n#{n} noir#{n>1 and 's' or ''}\n#{txt}"
    UIManager\setDirty @, -> "ui", @[1][1].dimen
    true

  .onCloseWidget = =>
    UIManager\setDirty nil, "full"

  .onHold = =>
    jeu\commencer!
    @dessinerPieces!
    true

  .onTap = (__, g) =>
    :x, :y = g.pos
    x = 1 + floor (x-.5*@padding)/@u
    y = 1 + floor (y-.5*@padding)/@u
    @joueur = jeu\placer x, y
    @dessinerPieces!
    jeu\sauver!

  .onTapClose = =>
    jeu\sauver!
    UIManager\close @

  .onShow = =>
    UIManager\setDirty @, -> "ui", @[1][1].dimen
    true


Othello = with WidgetContainer\extend
  name: "othello"
  is_doc_only: false

  .init = =>
    @ui.menu\registerToMainMenu @ if @ui and @ui.menu
    Dispatcher\registerAction("othello_show", {
        category: "none",
        event: "OthelloShow",
        title: _("Show othello"),
        device: true,
    }) if @ui and @ui.menu

  .addToMainMenu = (menu_items) =>
    menu_items.othello = text: _"Othello", sorting_hint: "more_tools", callback: -> @newOthello!

  .newOthello = => UIManager\show Plateau\new parent: @

  .onOthelloShow = => @newOthello!

-- Export Plateau class for Board Games plugin
{
  :Plateau
}

