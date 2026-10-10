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
jeu = require"bg_othello"
joueurs = {'blancs', 'noirs'}
DataStorage = require"datastorage"
AiOthello = require"ai_othello"
Adversaire = require"adversaire"
dialogue_partie = require"dialogue_partie"
ConfirmBox = require"ui/widget/confirmbox"
bg_ouverture = require"bg_ouverture"
Ouverture = bg_ouverture.Ouverture
Reglages = bg_ouverture.Reglages
CONFIG_SAV = "#{DataStorage\getDataDir!}/othello_config.sav"
PARTIE_SAV = "#{DataStorage\getDataDir!}/othello.sav"

-- Trace de journal, pcall : le module logger est absent en test pur.
dbg = (msg, ...) ->
  ok, logger = pcall require, "logger"
  logger.dbg(msg, ...) if ok and logger and logger.dbg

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
    @charger_config!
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
    @bb, @padding, @u = bb, padding, u

    @plateau = ImageWidget\new image: bb
    @scores = TextBoxWidget\new w: size, :face, text: "scores"
    @nouvelle_partie_button = Ouverture.bouton_nouvelle_partie {
      rappel: -> @ouvrir_nouvelle_partie!
    }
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
          @nouvelle_partie_button
        }
      }
    }
    @demarrer_ouverture!

  .charger_config = =>
    @config = {machine: false, joueur: 1, niveau: 5}
    @machine_reflechit = false
    @adversaire = nil
    @position_ai = nil
    if f = io.open CONFIG_SAV, "r"
      machine, joueur, niveau = (f\read!)\match "(%d+)%s+(%d+)%s+(%d+)"
      f\close!
      if machine
        @config.machine = machine == "1"
        @config.joueur = tonumber joueur or 1
        @config.niveau = tonumber niveau or 5
    @nb_machine = @config.machine and (3 - @config.joueur) or nil

  .sauver_config = =>
    if f = io.open CONFIG_SAV, "w"
      f\write "#{@config.machine and 1 or 0} #{@config.joueur} #{@config.niveau or 5}\n"
      f\close!

  .demarrer_partie = (cfg) =>
    Reglages.sauver "othello", {niveau: cfg.niveau, joueur: cfg.joueur}
    @appliquer_config cfg, true

  -- Applique une configuration. `reset` vide le plateau (nouvelle partie) ;
  -- sinon on garde le plateau chargé depuis la sauvegarde (reprise).
  .appliquer_config = (cfg, reset=false) =>
    cfg or= {}
    @config = {machine: cfg.machine and true or false, joueur: cfg.joueur or 1, niveau: cfg.niveau or 5}
    @nb_machine = @config.machine and (3 - @config.joueur) or nil
    jeu\commencer! if reset
    @sauver_config!
    @tour!

  -- Nombre de coups joués : le plateau de départ compte 4 pions.
  .coups_joues = =>
    n = 0
    for ligne in *jeu.plateau
      for cellule in *ligne
        n += 1 if cellule ~= 0
    max 0, n - 4

  -- Décide du mode d'ouverture (reprendre / nouvelle humaine) sans dialogue.
  .demarrer_ouverture = =>
    existe = false
    if f = io.open PARTIE_SAV, "r"
      existe = true
      f\close!
    _, fini = jeu\coup_possible!
    defauts = Reglages.charger "othello"
    choix = Ouverture.choisir {
      existe: existe
      finie: fini
      config: @config
      defauts: defauts
    }
    dbg "othello : ouverture", choix.mode
    if choix.mode == "reprendre"
      @appliquer_config choix.config, false
    else
      @appliquer_config choix.config, true

  -- Ouvre le dialogue de réglages (bouton « Nouvelle partie… »).
  .ouvrir_dialogue = =>
    defauts = Reglages.charger "othello"
    dialogue_partie.ouvrir {
      titre: "Othello"
      machine_possible: true
      niveau: defauts.niveau or 5
      rappel: (cfg) -> @demarrer_partie cfg
    }

  -- Bouton « Nouvelle partie… » : confirmation si une partie est en cours.
  .ouvrir_nouvelle_partie = =>
    _, fini = jeu\coup_possible!
    if Ouverture.doit_confirmer {coups_joues: @coups_joues!, finie: fini}
      dbg "othello : confirmation abandon"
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

  .tour = =>
    @dessinerPieces!
    return unless @config.machine
    return if @machine_reflechit
    coup_possible, fini = jeu\coup_possible!
    if not fini and jeu.joueur == @nb_machine
      @jouer_coup_machine!

  .jouer_coup_machine = =>
    @machine_reflechit = true
    @position_ai = AiOthello.depuis_plateau jeu.plateau, jeu.joueur
    @adversaire = Adversaire.nouveau {niveau: @config.niveau}
    @adversaire\reflechir @position_ai, (coup) -> @appliquer_coup_machine coup
    @dessinerPieces!

  .appliquer_coup_machine = (coup) =>
    @machine_reflechit = false
    if @adversaire
      @adversaire\fermer!
      @adversaire = nil
    if coup and coup ~= 0
      x, y = @position_ai\vers_xy coup
      jeu\placer x, y
    else
      jeu\passer!
    @position_ai = nil
    jeu\sauver!
    @tour!

  .fermer_adversaire = =>
    if @adversaire
      @adversaire\fermer!
      @adversaire = nil
    @machine_reflechit = false
    @position_ai = nil
    true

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
    txt = "#{b} blanc#{b>1 and 's' or ''}\n#{n} noir#{n>1 and 's' or ''}\n#{txt}"
    txt ..= "La machine réfléchit…" if @machine_reflechit
    @scores\setText txt
    UIManager\setDirty @, -> "ui", @[1][1].dimen
    true

  .onCloseWidget = =>
    if @adversaire
      @adversaire\fermer!
      @adversaire = nil
    @machine_reflechit = false
    @position_ai = nil
    @ges_events = {}
    UIManager\setDirty nil, "full"

  .onTap = (__, g) =>
    return true if @config.machine and (@machine_reflechit or jeu.joueur != @config.joueur)
    :x, :y = g.pos
    x = 1 + floor (x-.5*@padding)/@u
    y = 1 + floor (y-.5*@padding)/@u
    @joueur = jeu\placer x, y
    jeu\sauver!
    @tour!

  .onTapClose = =>
    jeu\sauver!
    UIManager\close @

  .onShow = =>
    UIManager\setDirty @, -> "ui", @[1][1].dimen
    -- Trace des coordonnées du bouton « Nouvelle partie… », pour les parcours
    -- de fumée (aucune capture lisible côté agent) : le bouton n'a ses
    -- dimensions qu'après le premier rafraîchissement.
    UIManager\scheduleIn 2, ->
      b = @nouvelle_partie_button
      if b and b.dimen
        dbg "othello : bouton nouvelle partie", b.dimen.x, b.dimen.y, b.dimen.w, b.dimen.h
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

