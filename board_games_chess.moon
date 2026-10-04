--
-- Chess Game Module for Board Games Plugin
-- This is the chess game implementation extracted from chess.koplugin
--
-- @module board_games_chess
--

Blitbuffer = require"ffi/blitbuffer"
CheckButton = require"ui/widget/checkbutton"
Button = require"ui/widget/button"
DataStorage = require"datastorage"
Device = require"device"
Font = require"ui/font"
FrameContainer = require"ui/widget/container/framecontainer"
Geom = require"ui/geometry"
GestureRange = require"ui/gesturerange"
ImageWidget = require"ui/widget/imagewidget"
InputContainer = require"ui/widget/container/inputcontainer"
RenderText = require("ui/rendertext")
Size = require"ui/size"
TextBoxWidget = require"ui/widget/textboxwidget"
UIManager = require"ui/uimanager"
VerticalGroup = require"ui/widget/verticalgroup"
HorizontalGroup = require"ui/widget/horizontalgroup"
WidgetContainer = require"ui/widget/container/widgetcontainer"
dump = require"dump"
time = require"ui/time"
_ = require"gettext"
import realpath from require"ffi/util"
import open from io
import floor, max, min from math
import format from string
import concat, remove from table
ui_common = require"ui_common"
jeu = require"echecs"
joueurs = {'blancs', 'noirs'}
blancs, noirs = 1, 2

Screen = Device.screen

size = 8
u = 1/size

sum = =>
  res = @[1]
  res += v for v in *@[2,]
  res


Chrono = with {}
  .init = (@en_pause) =>
    @reset! if not @[0]
    @

  .reset = (@en_pause) =>
    while remove @ do ->
    @[0] = time.now!
    @t = @[0]
    @_pauses = @en_pause and {{@[0]}} or {}
    @save!

  .pause = =>
    @en_pause = not @en_pause
    pause = @_pauses[#@_pauses]
    @t = time.now!
    if not pause or #pause == 2
      @_pauses[#@_pauses+1] = {@t}
    else
      pause[2] = @t
    @save!

  .pauses = (t) => sum([p[2] - p[1] for p in *@_pauses when p[2] and p[1] < t]) or 0

  .delta = (t=@t) =>
    delta, pauses = t - @[0], @pauses t
    delta - pauses or 0

  .temps = =>
    if not @en_pause
      @t = time.now!
    sec = time.split_s_us @delta!
    @save!
    format "%.2d:%.2d", sec / 60, sec % 60

  .save = =>
    with open "#{realpath DataStorage\getDataDir!}/chess_chrono#{@name}.sav", "w"
      \write dump {k, v for k, v in pairs @ when type(v) ~= "function"}
      \close!

Chrono.__index = Chrono
setmetatable Chrono, __call: (name, o) =>
  print @, name, o
  if not o
    print"#{realpath DataStorage\getDataDir!}/chess_chrono#{name}.sav"
    if f = open"#{realpath DataStorage\getDataDir!}/chess_chrono#{name}.sav"
      ctn = "return #{f\read'*a'}"
      f\close!
      o = ctn and load(ctn)!
      print o.t
  o or= {}
  o.name = name
  setmetatable o, @
  o\init!
  o


Plateau = with InputContainer\extend
  modal: true
  parent: nil
  width: Screen\getWidth!
  height: Screen\getHeight!

  gray, lightgray, white = Blitbuffer.COLOR_GRAY_B, Blitbuffer.COLOR_GRAY_D, Blitbuffer.COLOR_WHITE

  .init = =>
    return if not Device\isTouchDevice!
    jeu\charger!
    @joueur = jeu.joueur
    @sans_verification = G_reader_settings\readSetting "chess_sans_verification", false
    jeu.sans_verification = @sans_verification
    padding = Size.padding.fullscreen
    @width, @height = Screen\getWidth!, Screen\getHeight!
    width, height = @width - 2*padding, @height - 2*padding
    size, max_size = min(width, height), .75*max(width, height)
    if size > max_size
      size = max_size
    -- Calculer u pour que 8 cases + coordonnées + bordures = size
    u = size/9
    coord_w = u/2  -- largeur colonne de chiffres
    coord_h = u/2  -- hauteur ligne de lettres
    plateau_size = u * 8
    -- Créer un plateau pour l'échiquier + coordonnées + bordures symétriques
    bb = Blitbuffer.new coord_w + plateau_size + coord_w, coord_h + plateau_size + coord_h
    bb\fill Blitbuffer.COLOR_WHITE
    -- Zone de clic : seulement sur l'échiquier 8x8 (pas sur les coordonnées)
    @ges_events.Tap = {GestureRange\new ges: "tap", range: Geom\new x: padding + coord_w, y: padding + coord_h, w: plateau_size, h: plateau_size}
    face = Font\getFace "scfont", 24
    pieces_size = (@width*@height)^(1/3) / 128 * 72
    pieces = Font\getFace "scfont", pieces_size
    coord_face = Font\getFace "scfont", u/4
    vertical = @height > @width
    zone = Geom\new
      x: vertical and 0 or @width - (@width - size)/2
      y: vertical and (@height - (@height - size)/2) or 0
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
    @bb, @pieces, @coord_face, @padding, @u, @coord_w, @coord_h = bb, pieces, coord_face, padding, u, coord_w, coord_h

    @plateau = ImageWidget\new image: bb
    @scores = TextBoxWidget\new w: size, :face, text: ""
    message_face = Font\getFace "scfont", 18
    @message = TextBoxWidget\new w: size, face: message_face, text: "", fgcolor: Blitbuffer.COLOR_DARK_GRAY

    group = vertical and VerticalGroup or HorizontalGroup
    vgroup = vertical and HorizontalGroup or VerticalGroup
    buttons = [Button\new{
      text: p[1],
      text_font_size: pieces_size/1.5,
      text_font_bold: false,
      callback: ->
        jeu.a_promouvoir\promouvoir p[2]
        jeu.a_promouvoir = nil
        @spacer[1] = nil
        jeu\sauver!
        @dessinerPieces!
      width: .1*width
    } for p in *{
      {"♕", jeu.Dame}, {"♖", jeu.Tour},
      {"♘", jeu.Cavalier}, {"♗", jeu.Fou}
    }]
    @spacer = WidgetContainer\new dimen: Geom\new(vertical and {h: 3*@padding, w: size} or {w: 3*@padding, h:size})
    @buttons = HorizontalGroup\new buttons
    @check = CheckButton\new{
      text: _("Sans vérification")
      checked: @sans_verification
      single_line: true
      width: size
      parent: @
      callback: ->
        @sans_verification = @check.checked
        jeu.sans_verification = @sans_verification
        G_reader_settings\saveSetting "chess_sans_verification", @sans_verification
        G_reader_settings\close!
        @message\setText @sans_verification and "Vérifications désactivées" or "Vérifications activées"
        UIManager\setDirty @, -> "ui", @[1][1].dimen
    }
    @[1] = FrameContainer\new {
      background: Blitbuffer.COLOR_WHITE
      WidgetContainer\new {
        dimen: Geom\new h: @height, w: @width
        group\new{
          @plateau
          group\new {
            @spacer
            VerticalGroup\new{
              @scores
              @message
              @check
            }
          }
        }
      }
    }

    @init_chrono = (reset) ->
      chrono = {Chrono(blancs), Chrono(noirs)}
      c\init(i == @joueur) for i, c in ipairs chrono
      @afficher_chrono = ->
        @scores\setText concat [c\temps! for c in *chrono], "\n"
        UIManager\setDirty @, -> "ui", @scores.dimen
        UIManager\scheduleIn 10, @afficher_chrono
      if reset
        c\reset(i == @joueur) for i, c in ipairs chrono
      @chrono = ->
        c\pause! for c in *chrono
      @afficher_chrono!

    @init_chrono!
    @dessinerPieces!

  .dessinerPieces = =>
    @bb\setRotation 0
    u, coord_w, coord_h = @u, @coord_w, @coord_h

    -- Dessiner l'échiquier 8x8 (décalé de coord_w vers la droite et coord_h vers le bas)
    for y = 1, 8
      for x = 1, 8
        cellule = jeu.plateau[y] and jeu.plateau[y][x]
        -- Vérifier que la pièce en surbrillance existe toujours sur le plateau
        en_surbrillance = cellule and jeu.piece and cellule == jeu.piece
        @bb\paintRect (coord_w + (x-1)*u + 1), (coord_h + (y-1)*u + 1), u-1, u-1, en_surbrillance and lightgray or (x + y) % 2 == 0 and white or gray
        RenderText\renderUtf8Text @bb, (coord_w + (x-.92)*u + 1), (coord_h + (y-.15)*u + 1), @pieces, "#{cellule or ''}", true

    @dessinerCoordonnees (joueurs[jeu.joueur] == "noirs")

    UIManager\setDirty @, -> "ui", @[1][1].dimen
    true

  .dessinerCoordonnees = (noirs) =>
    u, coord_w, coord_h = @u, @coord_w, @coord_h

    -- Dessiner la colonne de chiffres (à gauche, largeur coord_w) et la ligne de lettres (en bas, hauteur coord_h)
    for joueur = (noirs and 2 or 0), (noirs and 0 or 2), (noirs and -2 or 2)
      @bb\setRotation joueur
      for i = 1, 8
        -- Chiffres à gauche
        chiffre = (joueur == 0) == (not noirs) and tostring(9 - i) or tostring(i)
        @bb\paintRect 1, (coord_h + (i-1)*u + 1), coord_w-1, u-1, white
        RenderText\renderUtf8Text @bb, (coord_w/2 - coord_w/4), (coord_h + (i-.4)*u + 1), @coord_face, chiffre, true

        -- Lettres en bas
        lettre = (joueur == 0) == (not noirs) and string.char(96 + i) or string.char(105 - i)
        @bb\paintRect (coord_w + (i-1)*u + 1), (coord_h + 8*u + 1), u-1, coord_h-1, white
        RenderText\renderUtf8Text @bb, (coord_w + (i-.5)*u + 1), (coord_h + 8*u + coord_h/2), @coord_face, lettre, true

    @bb\setRotation (noirs and 2 or 0)

  .onCloseWidget = =>
    UIManager\setDirty nil, "full"

  .onHold = =>
    jeu\commencer!
    @joueur = jeu.joueur
    @dessinerPieces!
    UIManager\unschedule @afficher_chrono
    @init_chrono true
    true

  .onTap = (__, g) =>
    -- Gère les taps sur l'échiquier: conversion de coordonnées écran -> plateau
    :x, :y = g.pos
    -- Utiliser la vraie position du plateau si disponible
    if not @plateau_x
      @plateau_x = @padding/2 + @coord_w
      @plateau_y = @padding/2 + @coord_h
    x = 1 + floor (x - @plateau_x)/@u
    y = 1 + floor (y - @plateau_y)/@u

    x = max 1, min #jeu.plateau[1], x
    y = max 1, min #jeu.plateau, y
    jeu\toucher{x, y}
    @promouvoirPiece! if jeu.a_promouvoir
    @message\setText jeu.message or ""
    @dessinerPieces!
    if @joueur ~= jeu.joueur
      @joueur = jeu.joueur
      @chrono!
    jeu\sauver!

  .onTapClose = =>
    jeu\sauver!
    UIManager\unschedule @afficher_chrono
    UIManager\close @

  .onShow = =>
    UIManager\setDirty @, -> "ui", @[1][1].dimen
    -- Mettre à jour la position réelle du plateau pour les calculs de toucher
    if @plateau.dimen
      @plateau_x = @plateau.dimen.x + @coord_w
      @plateau_y = @plateau.dimen.y + @coord_h
    true

  .promouvoirPiece = =>
    @spacer[1] = @buttons

-- Export the Plateau class
{
  :Plateau
}
