-- test/faux_koreader.moon
-- Installe dans package.loaded des doubles minimaux des modules KOReader
-- nécessaires au chargement et à l'instanciation des modules d'interface
-- (board_games_*) sans lancer KOReader.
--
-- Usage dans un test :  require "test.faux_koreader"  AVANT de require les
-- modules d'interface. Les doubles exposent aussi des points d'observation
-- (`UIManager.affichages`, `UIManager.fermetures`, `UIManager.dirties`).

-- Base commune aux classes de widgets : reproduit extend/new de KOReader
-- (EventListener) pour que `with X\extend` et `X\new{...}` fonctionnent.
base = {}
base.__index = base

base.extend = (sub) =>
  o = sub or {}
  setmetatable o, @
  @.__index = @
  o

base.new = (o) =>
  o = @\extend o
  o\init! if o.init
  o

widget = ->
  w = {}
  setmetatable w, base
  w.__index = w
  w

installer = (nom, valeur) -> package.loaded[nom] = valeur

-- Widgets génériques (aucune méthode propre n'est nécessaire au chargement).
pour_widget = {
  "ui/widget/imagewidget"
  "ui/widget/textboxwidget"
  "ui/widget/verticalgroup"
  "ui/widget/horizontalgroup"
  "ui/widget/checkbutton"
  "ui/widget/button"
  "ui/widget/buttondialog"
  "ui/widget/confirmbox"
  "ui/widget/infomessage"
  "ui/widget/inputdialog"
  "ui/widget/multiinputdialog"
  "ui/widget/textwidget"
  "ui/widget/overlapgroup"
  "ui/widget/container/rightcontainer"
  "ui/widget/container/centercontainer"
}
for nom in *pour_widget
  installer nom, widget!

installer "ui/widget/container/inputcontainer", widget!
installer "ui/widget/container/widgetcontainer", widget!

-- ButtonDialog : valide la STRUCTURE de `buttons` a la construction.
-- KOReader attend une table de LIGNES, chaque ligne etant une table de
-- boutons {text = chaine, callback = fonction}. Un bouton nu place au premier
-- niveau (donc pris pour une ligne vide) fait echouer la construction : c'est
-- exactement le defaut que ce faux doit attraper.
valider_boutons = (buttons) ->
  return true if buttons == nil
  unless type(buttons) == "table"
    error "ButtonDialog : buttons doit etre une table de lignes"
  for i, ligne in ipairs buttons
    unless type(ligne) == "table"
      error "ButtonDialog : ligne invalide #{i} (#{type ligne}), une ligne est une table de boutons"
    unless #ligne > 0
      error "ButtonDialog : ligne invalide #{i} (vide), une ligne contient au moins un bouton"
    for j, bouton in ipairs ligne
      unless type(bouton) == "table"
        error "ButtonDialog : ligne invalide #{i}, bouton #{j} : #{type bouton}, un bouton est une table"
      unless type(bouton.text) == "string"
        error "ButtonDialog : ligne invalide #{i}, bouton #{j} : text manquant ou non chaine"
      unless type(bouton.callback) == "function"
        error "ButtonDialog : ligne invalide #{i}, bouton #{j} : callback manquant ou non fonction"
  true

ButtonDialog = setmetatable {
  init: (o) -> valider_boutons o.buttons
}, base
installer "ui/widget/buttondialog", ButtonDialog

-- UIManager : journalise affichages / fermetures pour les assertions.
UIManager = {
  affichages: {}
  fermetures: {}
  dirties: {}
  planifies: {}
}
UIManager.show = (widget) =>
  @affichages[#@affichages + 1] = widget
  true
UIManager.close = (widget) =>
  @fermetures[#@fermetures + 1] = widget
  true
UIManager.setDirty = (widget) =>
  @dirties[#@dirties + 1] = widget
  true
UIManager.scheduleIn = (delai, fn) =>
  @planifies[#@planifies + 1] = fn
  fn
UIManager.unschedule = (fn) =>
  @planifies = [f for f in *@planifies when f != fn]
  nil
UIManager.nextTick = (fn, ...) =>
  @planifies[#@planifies + 1] = fn
  true
installer "ui/uimanager", UIManager

-- Périphériques.
-- Écran factice : les dimensions sont des CHAMPS modifiables (portrait 600x800
-- par défaut). Un test les change pour simuler un passage en paysage :
-- `Device.screen.w`, `Device.screen.h` (ou faux.fixer_taille w, h) puis
-- `getWidth!`/`getHeight!` rendent la nouvelle taille — voir test_bg_plateau.
Screen = {
  w: 600
  h: 800
  night_mode: false
  getWidth: => @w
  getHeight: => @h
  -- Echelle dp -> px : identité par défaut (facteur 1). Un test peut la
  -- remplacer par (_, dp) -> dp * facteur pour simuler une densité plus forte.
  scaleBySize: (_, dp) -> dp
}
Device = {screen: Screen}
Device.isTouchDevice = -> true
installer "device", Device

-- Blitbuffer : seulement les couleurs et les constructeurs utilisés.
Blitbuffer = {
  COLOR_BLACK: 0x000000
  COLOR_WHITE: 0xFFFFFF
  COLOR_GRAY_B: 0xBBBBBB
  COLOR_GRAY_D: 0xDDDDDD
  COLOR_GRAY: 0x888888
  COLOR_DARK_GRAY: 0x444444
  COLOR_GREEN: 0x00FF00
  new: (largeur, hauteur) ->
    bb = {}
    bb.L = largeur or 0
    bb.H = hauteur or 0
    bb.fill = (->)
    bb.getWidth = => @L
    bb.getHeight = => @H
    bb.getType = => 1
    bb.paintCircle = (->)
    bb.paintRect = (->)
    bb.setRotation = (->)
    bb.blitFrom = (->)
    bb.rotatedCopy = (deg) =>
      rc = {}
      rc.L = @L
      rc.H = @H
      rc.getWidth = => @L
      rc.getHeight = => @H
      rc.free = (->)
      rc.blitFrom = (->)
      rc
    bb.free = (->)
    bb
  Color8A: (a, alpha) -> {a: a, alpha: alpha}
}
installer "ffi/blitbuffer", Blitbuffer

installer "gettext", (s) -> s
installer "ui/geometry", {new: (o) -> o or {}}
installer "ui/gesturerange", {new: (o) -> o or {}}
installer "ui/font", {getFace: -> {}}
installer "ui/rendertext", {renderUtf8Text: (->)}
installer "ui/size", {
  padding: {default: 5, fullscreen: 10, large: 5, button: 5, buttontable: 5}
  line: {medium: 1}
  border: {default: 1, window: 1.5}
  radius: {window: 1}
}

-- FrameContainer : le vrai (frontend/ui/widget/container/framecontainer.lua)
-- peint son enfant a `x + margin + bordersize + padding_left` (et de meme en y),
-- avec bordersize = Size.border.window, padding = Size.padding.default et
-- margin = 0 par defaut. Le double reproduit CE decalage : les tests peuvent
-- ainsi detecter un dessin desaligne des coordonnees de taps de la disposition.
FrameContainer = setmetatable {
  init: =>
    taille = package.loaded["ui/size"]
    @bordersize or= taille.border.window
    @padding or= taille.padding.default
    @margin or= 0
    @_padding_left = @padding_left or @padding
    @_padding_top = @padding_top or @padding
    @decalage_x = @margin + @bordersize + @_padding_left
    @decalage_y = @margin + @bordersize + @_padding_top
  paintTo: (bb, x, y) =>
    @enfant_x = x + @decalage_x
    @enfant_y = y + @decalage_y
    @[1]\paintTo bb, @enfant_x, @enfant_y if @[1] and @[1].paintTo
    true
}, base
installer "ui/widget/container/framecontainer", FrameContainer
installer "dump", -> ""
installer "ui/time", {
  now: (-> 0)
  split_s_us: (-> 0, 0)
  to_ms: (-> 0)
}
installer "ffi/util", {realpath: (p) -> p}
installer "apps/reader/readerui", {}
installer "dispatcher", {registerAction: (->)}

{
  :base
  :widget
  :UIManager
  fixer_taille: (w, h) ->
    Screen.w = w
    Screen.h = h
}
