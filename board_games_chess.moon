--
-- Chess Game Module for Board Games Plugin
-- This is the chess game implementation extracted from chess.koplugin
--
-- @module board_games_chess
--

Blitbuffer = require"ffi/blitbuffer"
CheckButton = require"ui/widget/checkbutton"
Button = require"ui/widget/button"
ConfirmBox = require"ui/widget/confirmbox"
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
jeu = require"bg_echecs"
AdversaireUci = require"adversaire_uci"
CoupsUci = require"coups_uci"
Uci = require"bg_uci"
{ :Ouverture, :Reglages } = require"bg_ouverture"
joueurs = {'blancs', 'noirs'}
blancs, noirs = 1, 2

-- Trace de journal : sert aux parcours de fumée à vérifier le mode d'ouverture
-- et l'absence de dialogue. pcall : absent en test pur.
dbg = (...) ->
  ok, logger = pcall require, "logger"
  logger.dbg(...) if ok and logger and logger.dbg

-- Second fichier : config de la partie contre la machine (adversaire, couleur
-- de l'humain, niveau). Le format de chess.sav (jeu.sauver) n'est pas touché.
CHEMIN_CONFIG = do
  ok, DataStorage = pcall require, "datastorage"
  ok and "#{DataStorage\getDataDir!}/chess_machine.sav"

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
        if @promotion_en_attente
          d, a = @promotion_en_attente[1], @promotion_en_attente[2]
          @ajouter_coup_uci CoupsUci.vers_uci d, a, p[2]
          @promotion_en_attente = nil
        jeu\sauver!
        @dessinerPieces!
        @jouer_machine!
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
    @nouvelle = Ouverture.bouton_nouvelle_partie {
      texte: "Nouvelle partie…"
      rappel: -> @nouvelle_partie_bouton!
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
              @nouvelle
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
    @initialiser_partie!

  .dessinerPieces = =>
    @bb\setRotation 0
    u, coord_w, coord_h = @u, @coord_w, @coord_h

    -- Dessiner l'échiquier 8x8 (décalé de coord_w vers la droite et coord_h
    -- vers le bas). En vue noire (@retourne), la case de jeu est retournée.
    for cy = 1, 8
      for cx = 1, 8
        {x, y} = CoupsUci.ecran_vers_jeu cx, cy, @retourne
        cellule = jeu.plateau[y] and jeu.plateau[y][x]
        -- Vérifier que la pièce en surbrillance existe toujours sur le plateau
        en_surbrillance = cellule and jeu.piece and cellule == jeu.piece
        @bb\paintRect (coord_w + (cx-1)*u + 1), (coord_h + (cy-1)*u + 1), u-1, u-1, en_surbrillance and lightgray or (x + y) % 2 == 0 and white or gray
        RenderText\renderUtf8Text @bb, (coord_w + (cx-.92)*u + 1), (coord_h + (cy-.15)*u + 1), @pieces, "#{cellule or ''}", true

    @dessinerCoordonnees @retourne

    UIManager\setDirty @, -> "ui", @[1][1].dimen
    true

  .dessinerCoordonnees = (retourne) =>
    u, coord_w, coord_h = @u, @coord_w, @coord_h
    @bb\setRotation 0

    -- Colonne de chiffres (gauche) et ligne de lettres (bas), inversées en
    -- vue noire : la rangée 1 et la colonne h sont alors en haut/gauche.
    for i = 1, 8
      y = retourne and 9 - i or i
      chiffre = tostring 9 - y
      @bb\paintRect 1, (coord_h + (i-1)*u + 1), coord_w-1, u-1, white
      RenderText\renderUtf8Text @bb, (coord_w/2 - coord_w/4), (coord_h + (i-.4)*u + 1), @coord_face, chiffre, true

      x = retourne and 9 - i or i
      lettre = string.char 96 + x
      @bb\paintRect (coord_w + (i-1)*u + 1), (coord_h + 8*u + 1), u-1, coord_h-1, white
      RenderText\renderUtf8Text @bb, (coord_w + (i-.5)*u + 1), (coord_h + 8*u + coord_h/2), @coord_face, lettre, true

  -- Fermeture : annule la réflexion, ferme le moteur (aucun processus
  -- orphelin), vide les zones tactiles et déplanifie les tâches.
  .onCloseWidget = =>
    @fermer_adversaire!
    if @afficher_chrono
      UIManager\unschedule @afficher_chrono
    @ges_events = {}
    UIManager\setDirty nil, "full"

  -- Bouton « Nouvelle partie… » : remplace l'ancien appui long (supprimé).
  -- Demande confirmation si une partie avec au moins un coup joué et non
  -- terminée est en cours, puis ouvre le dialogue de réglages.
  .nouvelle_partie_bouton = =>
    n = #(jeu.historique or {})
    finie = n > 0 and @est_finie! or false
    if Ouverture.doit_confirmer {coups_joues: n, finie: finie}
      @confirm_abandon = ConfirmBox\new {
        text: "Abandonner la partie en cours ?"
        modal: true
        ok_text: "Abandonner"
        cancel_text: "Annuler"
        ok_callback: (-> @nouvelle_partie!)
        cancel_callback: (-> true)
      }
      UIManager\show @confirm_abandon
    else
      @nouvelle_partie!

  -- Nouvelle partie : remet le plateau à zéro et ouvre le dialogue de
  -- réglages (adversaire, couleur, niveau).
  .nouvelle_partie = =>
    @fermer_adversaire!
    jeu\commencer!
    @joueur = jeu.joueur
    @coups_uci = {}
    @machine = false
    @couleur_humain = blancs
    @retourne = false
    @promotion_en_attente = nil
    @dessinerPieces!
    if @afficher_chrono
      UIManager\unschedule @afficher_chrono
    @init_chrono true
    @ouvrir_dialogue!

  .onTap = (__, g) =>
    -- Bloque les taps humains pendant la réflexion de la machine et hors du
    -- tour de l'humain (contre la machine).
    if @machine and (@reflexion or jeu.joueur != @couleur_humain)
      @message\setText "C'est à la machine de jouer."
      UIManager\setDirty @, -> "ui", @message.dimen
      return
    -- Gère les taps sur l'échiquier: conversion de coordonnées écran -> plateau
    :x, :y = g.pos
    -- Utiliser la vraie position du plateau si disponible
    if not @plateau_x
      @plateau_x = @padding/2 + @coord_w
      @plateau_y = @padding/2 + @coord_h
    cx = 1 + floor (x - @plateau_x)/@u
    cy = 1 + floor (y - @plateau_y)/@u

    cx = max 1, min 8, cx
    cy = max 1, min 8, cy
    {px, py} = CoupsUci.ecran_vers_jeu cx, cy, @retourne
    joueur_avant = jeu.joueur
    depart_avant = jeu.piece and {jeu.piece.position[1], jeu.piece.position[2]}
    jeu\toucher{px, py}
    if jeu.joueur != joueur_avant
      -- Le coup a effectivement été joué : mémorise sa notation UCI.
      if jeu.a_promouvoir
        @promotion_en_attente = {depart_avant, {px, py}}
        @promouvoirPiece!
      else
        @ajouter_coup_uci CoupsUci.vers_uci(depart_avant, {px, py})
    @message\setText jeu.message or ""
    @dessinerPieces!
    if @joueur ~= jeu.joueur
      @joueur = jeu.joueur
      @chrono! if @chrono
    jeu\sauver!
    @jouer_machine!

  .onTapClose = =>
    jeu\sauver!
    @sauver_config!
    if @afficher_chrono
      UIManager\unschedule @afficher_chrono
    UIManager\close @

  .onShow = =>
    UIManager\setDirty @, -> "ui", @[1][1].dimen
    -- Mettre à jour la position réelle du plateau pour les calculs de toucher
    if @plateau.dimen
      @plateau_x = @plateau.dimen.x + @coord_w
      @plateau_y = @plateau.dimen.y + @coord_h
    -- Le dialogue de nouvelle partie est ouvert ici, une fois le plateau
    -- empilé : sinon le plateau le recouvre. Réservé au premier affichage
    -- (une reprise de sauvegarde n'ouvre rien, cf. initialiser_partie).
    if @dialogue_a_ouvrir
      @dialogue_a_ouvrir = false
      @ouvrir_dialogue!
    true

  .promouvoirPiece = =>
    @spacer[1] = @buttons

  -- --- Partie contre la machine ---------------------------------------------

  -- Au lancement : l'ouverture décide de reprendre une partie en cours ou
  -- d'en démarrer une nouvelle, SANS ouvrir de dialogue (le bouton
  -- « Nouvelle partie… » sert aux réglages). La logique vient de bg_ouverture.
  .initialiser_partie = =>
    @reglages = Reglages.charger "chess"
    @dialogue_a_ouvrir = false
    mode = "nouvelle_humaine"
    if jeu.historique and #jeu.historique > 0
      cfg = @lire_config! or {machine: false, joueur: @reglages.joueur, niveau: @reglages.niveau}
      finie = @est_finie!
      choix = Ouverture.choisir {existe: true, finie: finie, config: cfg, defauts: @reglages}
      mode = choix.mode
      @appliquer_config choix.config or cfg
    else
      choix = Ouverture.choisir {existe: false, defauts: @reglages}
      mode = choix.mode
      @appliquer_config choix.config
    dbg "echecs : ouverture", mode

  -- Mat ou pat : le joueur au trait n'a plus aucun coup légal.
  .est_finie = =>
    return false unless jeu.plateau
    joueur = jeu.joueur
    for ligne in *jeu.plateau
      for p in *ligne
        if p and p.couleur == joueur
          for x = 1, #jeu.plateau[1]
            for y = 1, #jeu.plateau
              if jeu\verifier_coup {x, y}, p, false, false, jeu.sans_verification
                return false
    true

  -- Ouvre le dialogue commun (agent U1). Repli sans le module : deux joueurs.
  .ouvrir_dialogue = =>
    binaire = Uci.localiser_binaire!
    @binaire = binaire
    ok, dlg = pcall require, "dialogue_partie"
    niveau = @reglages and @reglages.niveau or 5
    if ok and type(dlg) == "table" and dlg.ouvrir
      dlg.ouvrir {
        titre: "Échecs"
        niveau: niveau
        machine_possible: binaire != nil
        rappel: (cfg) -> @appliquer_config cfg
      }
      unless binaire
        @message\setText "Moteur Stockfish introuvable : placez le binaire dans " .. concat(Uci.emplacements!, ", ") .. " (partie à deux joueurs possible)."
        UIManager\setDirty @, -> "ui", @message.dimen
    else
      @message\setText "Dialogue de partie indisponible : partie à deux joueurs."
      @appliquer_config {machine: false, joueur: blancs, niveau: niveau}

  -- Applique la configuration du dialogue (ou de la sauvegarde).
  .appliquer_config = (cfg) =>
    cfg or= {}
    @fermer_adversaire!
    @machine = cfg.machine and true or false
    @couleur_humain = cfg.joueur or blancs
    @niveau = cfg.niveau or @niveau or 5
    @retourne = @machine and @couleur_humain == noirs
    @couleur_machine = @couleur_humain == blancs and noirs or blancs
    @promotion_en_attente = nil
    if @machine
      chemin = @binaire or Uci.localiser_binaire!
      @adversaire = AdversaireUci.nouveau {niveau: @niveau, chemin: chemin, uimanager: UIManager}
      ok, err = @adversaire\demarrer!
      unless ok
        @adversaire = nil
        @machine = false
        @retourne = false
        @message\setText "Moteur indisponible (#{err or 'inconnu'}) : partie à deux joueurs."
    @coups_uci = CoupsUci.historique_vers_uci jeu.historique or {}
    @joueur = jeu.joueur
    @dessinerPieces!
    @sauver_config!
    @reglages or= {}
    @reglages.niveau = @niveau
    @reglages.joueur = @couleur_humain
    Reglages.sauver "chess", {niveau: @niveau, joueur: @couleur_humain}
    @jouer_machine!

  .fermer_adversaire = =>
    if @adversaire
      @adversaire\annuler!
      @adversaire\fermer!
      @adversaire = nil

  -- Déclenche la réflexion de la machine si c'est son tour. Non bloquant.
  .jouer_machine = =>
    return unless @machine and @adversaire and @adversaire\disponible!
    return if @reflexion or jeu.a_promouvoir
    return unless jeu.joueur == @couleur_machine
    @reflexion = true
    @message\setText "réfléchit…"
    UIManager\setDirty @, -> "ui", @message.dimen
    @adversaire\reflechir {coups_uci: @coups_uci, fen: nil}, (coup) -> @reponse_machine coup

  -- Réponse de la machine : conversion et application par bg_echecs.moon.
  -- Un coup illégal est journalisé et affiché, jamais fatal.
  .reponse_machine = (coup) =>
    @reflexion = false
    return unless @machine and @adversaire
    if not coup
      @message\setText "Le moteur n'a pas répondu."
      UIManager\setDirty @, -> "ui", @message.dimen
      return
    ok, err = CoupsUci.appliquer jeu, coup
    unless ok
      print "adversaire_uci: coup machine refusé #{coup}: #{err}"
      @message\setText "Coup machine refusé (#{coup}) : #{err or ''}"
      @dessinerPieces!
      return
    @coups_uci[#@coups_uci+1] = coup
    @joueur = jeu.joueur
    @chrono! if @chrono
    @message\setText jeu.message or "Coup machine : #{coup}"
    @dessinerPieces!
    jeu\sauver!

  .ajouter_coup_uci = (uci) =>
    @coups_uci[#@coups_uci+1] = uci if uci

  .lire_config = =>
    return nil unless CHEMIN_CONFIG
    f = open CHEMIN_CONFIG
    return nil unless f
    txt = f\read"*a"
    f\close!
    ok, cfg = pcall load, "return #{txt}"
    (ok and type(cfg) == "table") and cfg or nil

  .sauver_config = =>
    return unless CHEMIN_CONFIG
    f = open CHEMIN_CONFIG, "w"
    return unless f
    f\write dump {machine: @machine, joueur: @couleur_humain, niveau: @niveau}
    f\close!

-- Export the Plateau class
{
  :Plateau
}
