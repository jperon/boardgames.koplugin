-- board_games_rithmomachia.moon
-- Interface graphique de la Rithmomachie, branchée sur le moteur de règles
-- complet ai_rithmomachia.moon (source de vérité de la partie, humains comme
-- machine). Toute la décision (config de victoires, tap -> coup, sélection,
-- texte d'état) vit dans le module pur victoires_ui.moon, testé sans KOReader ;
-- ce fichier ne fait que le rendu et le câblage KOReader.
--
-- Jalons couverts :
--   1. sauvegarde/reprise via jeu\exporter! / Moteur.importer ;
--   2. écran de choix des victoires (conditions §5 + seuils), mémorisé et
--      rappelé dans la ligne d'état ;
--   3. plateau interactif (sélection, destinations régulières/irrégulières,
--      captures distinguées, choix explicite en cas de destination ambiguë,
--      réintroduction depuis la réserve, réserves et valeurs affichées,
--      fin de partie avec raison_fin! / vainqueur!) ;
--   4. adversaire machine via dialogue_partie + adversaire.moon, taps bloqués
--      pendant la réflexion, fermeture propre.

Blitbuffer = require "ffi/blitbuffer"
Device = require "device"
Dispatcher = require "dispatcher"
Font = require "ui/font"
Geom = require "ui/geometry"
GestureRange = require "ui/gesturerange"
ImageWidget = require "ui/widget/imagewidget"
InputContainer = require "ui/widget/container/inputcontainer"
FrameContainer = require "ui/widget/container/framecontainer"
CenterContainer = require "ui/widget/container/centercontainer"
RightContainer = require "ui/widget/container/rightcontainer"
OverlapGroup = require "ui/widget/overlapgroup"
VerticalGroup = require "ui/widget/verticalgroup"
HorizontalGroup = require "ui/widget/horizontalgroup"
RenderText = require "ui/rendertext"
Size = require "ui/size"
TextWidget = require "ui/widget/textwidget"
Button = require "ui/widget/button"
ButtonDialog = require "ui/widget/buttondialog"
UIManager = require "ui/uimanager"
WidgetContainer = require "ui/widget/container/widgetcontainer"
_ = require "gettext"
Screen = Device.screen

import ceil, abs, min, max, floor from math
import insert, remove from table
import open from io

Moteur = require "ai_rithmomachia"
V = require "victoires_ui"
BLANC, NOIR = V.BLANC, V.NOIR
ROWS, COLS = V.ROWS, V.COLS

-- Fichier de sauvegarde dédié (ne lit plus l'ancien format de rithmomachia.moon).
ok_ds, DataStorage = pcall require, "datastorage"
SAV = ok_ds and "#{DataStorage.getDataDir!}/rithmomachia_partie.txt" or nil

-- Valeur d'une pièce du moteur (somme des étages pour une pyramide).
valeur_de = (p) ->
  return 0 unless p
  return p.valeur unless p.forme == "pyramide"
  s = 0
  s += e.valeur for e in *p.etages
  s

-- ===========================================================================
-- Rendu des pièces (batch buffer par pièce)
-- ===========================================================================
class UIPiece
  new: (@piece, @u, @font) =>
    @r = floor @u * 0.4
    @size = floor(2 * @r) + 4
    @bb = Blitbuffer.new @size, @size
    @cx = floor @size / 2
    @cy = floor @size / 2
    bg = @piece.couleur == NOIR and Blitbuffer.COLOR_BLACK or Blitbuffer.COLOR_WHITE
    @bb\fill bg
    @shape_color = @piece.couleur == NOIR and Blitbuffer.COLOR_WHITE or Blitbuffer.COLOR_BLACK
    @_dessiner_base!
    @_ajouter_texte!

  _dessiner_base: => error "Must implement _dessiner_base"

  _ajouter_texte: =>
    v = valeur_de @piece
    if v and v > 0
      text = "#{v}"
      fw = floor @u * 0.2
      dx = floor((fw * 0.9 * #text) / 2)
      dy = -floor(fw * 1)
      text_color = @piece.couleur == NOIR and Blitbuffer.COLOR_BLACK or Blitbuffer.COLOR_WHITE
      RenderText\renderUtf8Text @bb, @cx - dx, @cy - dy, @font, text, true, true, text_color

  draw: (dest_bb, x, y) =>
    dest_bb\blitFrom @bb, x - floor(@size / 2), y - floor(@size / 2)

  free: => @bb\free!

class UIRond extends UIPiece
  _dessiner_base: =>
    @bb\paintCircle @cx, @cy, @r, @shape_color
    @bb\paintCircle @cx, @cy, @r, @shape_color, 1

class UITriangle extends UIPiece
  _dessiner_base: =>
    c = @shape_color
    for y = @cy - @r, @cy + @r
      progress = (y - (@cy - @r)) / (2 * @r)
      span = floor(@r * progress)
      @bb\paintRect @cx - span, y, 2 * span, 1, c

class UICarre extends UIPiece
  _dessiner_base: =>
    c = @shape_color
    @bb\paintRect @cx - @r, @cy - @r, 2 * @r, 2 * @r, c
    @bb\paintRect @cx - @r, @cy - @r, 2 * @r, 1, c
    @bb\paintRect @cx - @r, @cy + @r, 2 * @r + 1, 1, c
    @bb\paintRect @cx - @r, @cy - @r, 1, 2 * @r, c
    @bb\paintRect @cx + @r, @cy - @r, 1, 2 * @r + 1, c

class UIPyramide extends UIPiece
  _dessiner_base: =>
    c = @shape_color
    for y = @cy - @r, @cy
      progress = (y - (@cy - @r)) / @r
      span = floor(@r * progress)
      @bb\paintRect @cx - span, y, 2 * span, 1, c
    @bb\paintRect @cx - @r, @cy, @r * 2, @r, c

UI_CLASSES = {rond: UIRond, triangle: UITriangle, carre: UICarre, pyramide: UIPyramide}

-- ===========================================================================
-- Widget plateau
-- ===========================================================================
Plateau = with InputContainer\extend
  modal: true
  parent: nil
  width: Screen\getWidth!
  height: Screen\getHeight!

  .init = =>
    return unless Device\isTouchDevice!

    @width = Screen\getWidth!
    @height = Screen\getHeight!
    padding = Size.padding.fullscreen
    @u = floor @height / ROWS
    board_w = @u * COLS
    @sidebar_x = board_w
    @sidebar_w = @width - board_w

    @font = Font\getFace "scfont", max(8, floor(@u * 0.28))

    @bb = Blitbuffer.new @width, @height
    @image_widget = ImageWidget\new image: @bb

    @selection = nil
    @dests = nil
    @reserve_selection = nil
    @sprites = {}
    @message = ""
    @machine = false
    @reflexion = false
    @adversaire = nil
    @couleur_humain = BLANC
    @niveau = 5
    @nul_apres = 100
    @victoires = V.defaut!
    @vsel = V.selection_depuis_config @victoires

    -- Boutons de la colonne latérale.
    @settings_button = Button\new {
      text: "⚙", text_font_face: "scfont", text_font_size: 26
      bordersize: 0, padding: 4
      callback: -> @show_menu!
    }
    @close_button = Button\new {
      text: "✖", text_font_face: "scfont", text_font_size: 26
      bordersize: 0, padding: 4
      callback: ->
        UIManager\close @
        UIManager\setDirty nil, "full"
    }
    @reserve_button = Button\new {
      text: "R", text_font_face: "scfont", text_font_size: 26
      bordersize: 0, padding: 4
      callback: -> @mode_reintroduction!
    }
    @event_text_widget = TextWidget\new {
      text: @message
      face: Font\getFace("scfont", 14)
      width: max(40, @sidebar_w - 8)
      alignment: "center"
    }

    @[1] = FrameContainer\new {
      background: Blitbuffer.COLOR_WHITE
      bordersize: 0
      padding: 0
      OverlapGroup\new {
        CenterContainer\new {
          dimen: Geom\new w: @width, h: @height
          @image_widget
        }
        RightContainer\new {
          dimen: Geom\new w: @width, h: @height
          CenterContainer\new {
            dimen: Geom\new w: max(60, @sidebar_w), h: @height
            VerticalGroup\new {
              align: "center"
              HorizontalGroup\new {
                @settings_button
                @reserve_button
                @close_button
              }
              FrameContainer\new {
                background: Blitbuffer.COLOR_WHITE
                bordersize: 0
                padding: 4
                @event_text_widget
              }
            }
          }
        }
      }
    }

    @ges_events.Tap = {
      GestureRange\new ges: "tap", range: Geom\new x: 0, y: 0, w: board_w, h: @height
    }

    -- État initial sûr : toute redraw avant le dialogue est valide.
    @jeu = Moteur.nouveau {victoires: @victoires, nul_apres: @nul_apres}

    -- Reprise d'une sauvegarde (config mémorisée) ou nouvelle partie. Le
    -- dialogue de victoires s'ouvre depuis .onShow (jamais depuis .init, sinon
    -- le plateau montré ensuite masquerait le dialogue).
    @_demande_faite = false
    @reprise = @charger!

  -- ===================== sauvegarde / reprise =====================
  .charger = =>
    return false unless SAV
    f = open SAV, "r"
    return false unless f
    txt = f\read "*a"
    f\close!
    return false unless txt and txt\find "rithmo"
    cfg = nil
    for ligne in txt\gmatch "[^\n]+"
      if ligne\match "^cfg="
        vals = [tonumber m for m in ligne\sub(5)\gmatch "[^,]+"]
        cfg = {machine: vals[1] == 1, joueur: vals[2] or BLANC, niveau: vals[3] or 5, nul: vals[4] or 100}
    ok, jeu = pcall Moteur.importer, txt
    return false unless ok and jeu
    @jeu = jeu
    @victoires = jeu.victoires
    @vsel = V.selection_depuis_config @victoires
    @nul_apres = jeu.nul_apres
    if cfg
      @machine = cfg.machine
      @couleur_humain = cfg.joueur
      @niveau = cfg.niveau
    @_preparer_adversaire!
    @dessiner!
    @jouer_machine!
    true

  .sauver = =>
    return unless SAV
    f = open SAV, "w"
    return unless f
    f\write @jeu\exporter!
    f\write "\ncfg=#{@machine and 1 or 0},#{@couleur_humain},#{@niveau},#{@nul_apres}"
    f\close!

  .effacer_sauvegarde = =>
    return unless SAV
    os.remove SAV

  -- ===================== écran de choix des victoires =====================

  -- Ouvre l'écran de choix des victoires (appelé depuis .onShow au premier
  -- affichage, depuis onHold et du menu Nouvelle partie).
  .demander_victoires = =>
    @selection, @dests, @reserve_selection = nil, nil, nil
    @afficher_victoires!

  -- Reconstruit le dialogue (toute modification le rouvre).
  .afficher_victoires = =>
    UIManager\close @dialogue_victoires if @dialogue_victoires
    lignes = {}
    for cle in *V.ORDRE
      coche = @vsel[cle] != nil
      insert lignes, {
        {
          text: (coche and "☑ " or "☐ ") .. V.LIBELLES[cle]
          callback: ->
            if coche
              @vsel[cle] = nil
            else
              @vsel[cle] = V.fusion cle
            @afficher_victoires!
        }
      }
      if coche
        conf = @vsel[cle]
        for p in *{"seuil", "chiffres", "pieces"}
          if V.DEFAUTS[cle][p] != nil
            meta = V.PARAMS[p]
            insert lignes, {
              {
                text: "    #{meta.libelle} : #{conf[p]}  (régler)"
                callback: -> @regler_param cle, p
              }
            }
    insert lignes, {{ text: "✔ Valider", callback: -> @valider_victoires! }}
    insert lignes, {{ text: "Annuler / défaut (bonis 100)", callback: ->
      @vsel = V.selection_depuis_config V.defaut!
      @afficher_victoires!
    }}
    @dialogue_victoires = ButtonDialog\new title: "Conditions de victoire", modal: true, buttons: lignes
    UIManager\show @dialogue_victoires

  .regler_param = (cle, p) =>
    meta = V.PARAMS[p]
    InputDialog = require "ui/widget/inputdialog"
    dlg = nil
    dlg = InputDialog\new {
      title: "#{V.LIBELLES[cle]} — #{meta.libelle}"
      input: "#{@vsel[cle][p]}"
      input_type: "number"
      description: "Entier ≥ #{meta.min}"
      modal: true
      buttons: {{
        { text: "Annuler", callback: -> UIManager\close dlg }
        { text: "OK", callback: ->
          txt = dlg.getInputText and dlg\getInputText! or dlg.input
          n = tonumber txt
          if n and n == floor(n) and n >= meta.min
            @vsel[cle][p] = n
          UIManager\close dlg
          @afficher_victoires!
        }
      }}
    }
    UIManager\show dlg

  .valider_victoires = =>
    ok, res = V.valider @vsel
    unless ok
      @message = res
      @dessiner_etat!
      return
    UIManager\close @dialogue_victoires
    @victoires = res
    @ouvrir_dialogue!

  -- ===================== dialogue adversaire / couleur / niveau =====================
  .ouvrir_dialogue = =>
    @jeu = Moteur.nouveau {victoires: @victoires, nul_apres: @nul_apres}
    @selection, @dests, @reserve_selection = nil, nil, nil
    @fermer_adversaire!
    ok, dlg = pcall require, "dialogue_partie"
    if ok and type(dlg) == "table" and dlg.ouvrir
      dlg.ouvrir {
        titre: "Rithmomachie"
        niveau: @niveau
        machine_possible: true
        rappel: (cfg) -> @appliquer_config cfg
      }
    else
      @message = "Dialogue indisponible : partie à deux joueurs."
      @appliquer_config {machine: false, joueur: BLANC, niveau: @niveau}

  .appliquer_config = (cfg) =>
    cfg or= {}
    @machine = cfg.machine and true or false
    @couleur_humain = cfg.joueur or BLANC
    @niveau = cfg.niveau or @niveau or 5
    @selection, @dests, @reserve_selection = nil, nil, nil
    @fermer_adversaire!
    @jeu = Moteur.nouveau {victoires: @victoires, nul_apres: @nul_apres}
    @_preparer_adversaire!
    @sauver!
    @dessiner!
    @jouer_machine!

  ._preparer_adversaire = =>
    @fermer_adversaire!
    if @machine
      ok, Adv = pcall require, "adversaire"
      if ok and Adv and Adv.nouveau
        @adversaire = Adv.nouveau {niveau: @niveau, uim: UIManager}
      else
        @machine = false
        @message = "Contrôleur machine indisponible."

  .fermer_adversaire = =>
    if @adversaire
      @adversaire\annuler!
      @adversaire\fermer!
      @adversaire = nil
    @reflexion = false

  -- ===================== machine =====================
  .jouer_machine = =>
    return unless @machine and @adversaire
    return if @reflexion or @jeu\vainqueur! != nil
    return unless @jeu.trait == (@couleur_humain == BLANC and NOIR or BLANC)
    @reflexion = true
    @dessiner_etat!
    @adversaire\reflechir @jeu, (coup) -> @reponse_machine coup

  .reponse_machine = (coup) =>
    @reflexion = false
    return unless @machine and @adversaire
    @jeu\jouer coup if coup
    @selection, @dests, @reserve_selection = nil, nil, nil
    @dessiner!
    @sauver!

  -- ===================== dessin =====================

  .sprite_de = (piece) =>
    s = @sprites[piece]
    unless s
      cls = UI_CLASSES[piece.forme]
      if cls
        s = cls piece, @u, @font
        @sprites[piece] = s
    s

  .dessiner = =>
    @bb\fill Blitbuffer.COLOR_WHITE
    u = @u
    black = Blitbuffer.COLOR_BLACK

    -- Damier + grille.
    for x = 1, COLS
      @bb\paintRect x * u, 0, 1, ROWS * u, black
    for y = 1, ROWS
      @bb\paintRect 0, y * u, COLS * u, 1, black
      @bb\paintRect COLS * u, y * u, 1, u, black
    for x = 1, COLS
      @bb\paintRect x * u, ROWS * u, 1, 1, black
    for y = 1, ROWS
      for x = 1, COLS
        @bb\paintRect (x - 1) * u + 1, (y - 1) * u + 1, u - 1, u - 1, Blitbuffer.COLOR_GRAY_E if (x + y) % 2 == 0

    -- Sélection.
    if @selection
      {sx, sy} = @selection
      @bb\paintRect (sx - 1) * u, (sy - 1) * u, u, 3, Blitbuffer.COLOR_GRAY_A
      @bb\paintRect (sx - 1) * u, (sy - 1) * u, 3, u, Blitbuffer.COLOR_GRAY_A
      @bb\paintRect (sx - 1) * u + u - 3, (sy - 1) * u, 3, u, Blitbuffer.COLOR_GRAY_A
      @bb\paintRect (sx - 1) * u, (sy - 1) * u + u - 3, u, 3, Blitbuffer.COLOR_GRAY_A

    -- Destinations (capture distinguée).
    for d in *(@dests or {})
      cx = floor (d.x - 1) * u + u / 2
      cy = floor (d.y - 1) * u + u / 2
      if d.capture
        @bb\paintRect floor((d.x - 1) * u + 1), floor((d.y - 1) * u + 1), u - 2, u - 2, Blitbuffer.COLOR_GRAY_A
        @bb\paintCircle cx, cy, floor(u / 4), Blitbuffer.COLOR_BLACK, 2
      else
        @bb\paintCircle cx, cy, floor(u / 6), Blitbuffer.COLOR_GRAY_8

    -- Pièces.
    for y = 1, ROWS
      for x = 1, COLS
        p = @jeu\piece x, y
        if p
          sprite = @sprite_de p
          sprite\draw @bb, floor((x - 1) * u + u / 2), floor((y - 1) * u + u / 2)

    @dessiner_sidebar!
    @dessiner_etat!
    UIManager\setDirty @, -> "ui", @[1].dimen
    true

  -- Colonne latérale : boutons + réserves (formes/valeurs).
  .dessiner_sidebar = =>
    u = @u
    x0 = @sidebar_x + 4
    @bb\paintRect @sidebar_x, 0, @sidebar_w, @height, Blitbuffer.COLOR_WHITE
    @bb\paintRect @sidebar_x, 0, 1, @height, Blitbuffer.COLOR_BLACK
    y = 4
    @bb\paintRect x0, y, max(1, @sidebar_w - 8), 1, Blitbuffer.COLOR_BLACK
    y += 4
    for j in *{NOIR, BLANC}
      label = j == NOIR and "Noirs" or "Blancs"
      RenderText\renderUtf8Text @bb, x0, y + floor(u * 0.6), @font, "#{label}", true
      y += floor u * 0.9
      for p in *(@jeu.reserve[j] or {})
        RenderText\renderUtf8Text @bb, x0, y + floor(u * 0.6), @font, V.etiquette_piece(p), true
        y += floor u * 0.75
      y += 4

  .dessiner_etat = =>
    txt = V.texte_etat @jeu, victoires: @victoires, machine: @machine, couleur_humain: @couleur_humain, message: @message
    @event_text_widget\setText txt
    UIManager\setDirty @, -> "ui", @[1].dimen
    true

  -- ===================== interaction =====================

  .mode_reintroduction = =>
    return if @jeu\vainqueur! != nil
    if @machine and @jeu.trait != @couleur_humain
      @message = "C'est à la machine de jouer."
      @dessiner_etat!
      return
    @selection, @dests = nil, nil
    @reserve_selection = nil
    reserve = V.reserve_du_trait @jeu
    if #reserve == 0
      @message = "Votre réserve est vide."
      @dessiner!
      return
    UIManager\close @dialogue_reserve if @dialogue_reserve
    lignes = {}
    for entry in *reserve
      insert lignes, {{
        text: "Réintroduire #{V.etiquette_piece entry}"
        callback: ->
          UIManager\close @dialogue_reserve
          @reserve_selection = entry
          @selection, @dests = nil, nil
          @message = "Placez #{V.etiquette_piece entry} sur une case libre de votre moitié."
          @dessiner!
      }}
    insert lignes, {{ text: "Annuler", callback: -> UIManager\close @dialogue_reserve }}
    @dialogue_reserve = ButtonDialog\new title: "Réintroduire une pièce capturée", modal: true, buttons: lignes
    UIManager\show @dialogue_reserve

  .onTap = (__, g) =>
    return if @jeu\vainqueur! != nil
    if @reflexion or (@machine and @jeu.trait != @couleur_humain)
      @message = "C'est à la machine de jouer."
      @dessiner_etat!
      return
    case = V.case_depuis_tap g.pos.x, g.pos.y, @u
    return unless case
    x, y = case[1], case[2]

    if @reserve_selection
      @tenter_retour x, y
      return

    if @selection
      if @selection[1] == x and @selection[2] == y
        @selection, @dests = nil, nil
        @message = ""
        @dessiner!
        return
      res = V.conseil_destination @dests or {}, x, y
      if res == nil
        @selectionner x, y
        return
      if res.choix
        @choisir_coup res.choix
        return
      @jouer_coup res
      return

    @selectionner x, y

  -- Sélectionne la pièce du joueur au trait en (x,y), ou signale l'erreur.
  .selectionner = (x, y) =>
    if V.piece_du_trait @jeu, x, y
      @selection = {x, y}
      @dests = V.destinations @jeu, x, y
      @message = ""
    else
      @selection, @dests = nil, nil
      @message = "Sélectionnez une pièce du joueur au trait."
    @dessiner!

  .tenter_retour = (x, y) =>
    map = V.retours_par_piece @jeu
    for d in *(map[@reserve_selection] or {})
      if d.x == x and d.y == y
        @jouer_coup d.coup
        return
    @message = "Réintroduction impossible : case occupée ou hors de votre moitié."
    @dessiner!

  -- Destination ambiguë : dialogue explicite (pyramide victime en bloc/étage).
  .choisir_coup = (coups) =>
    UIManager\close @dialogue_choix if @dialogue_choix
    lignes = {}
    i = 0
    for c in *coups
      i += 1
      desc = @decrire_coup c
      insert lignes, {{
        text: desc
        callback: ->
          UIManager\close @dialogue_choix
          @jouer_coup c
      }}
    insert lignes, {{ text: "Annuler", callback: -> UIManager\close @dialogue_choix }}
    @dialogue_choix = ButtonDialog\new title: "Plusieurs coups possibles ici", modal: true, buttons: lignes
    UIManager\show @dialogue_choix

  .decrire_coup = (c) =>
    if c.type == "retour"
      "Réintroduire #{V.etiquette_piece c.choix.entry} en #{c.arrivee[1]},#{c.arrivee[2]}"
    else
      base = "Déplacer en #{c.arrivee[1]},#{c.arrivee[2]}"
      if #c.victimes > 0
        vs = {}
        for v in *c.victimes
          pos = "en #{v.pos[1]},#{v.pos[2]}"
          pos ..= " (étage)" if v.etage
          insert vs, pos
        base .. " — capture " .. table.concat(vs, ", ")
      else
        base

  .jouer_coup = (coup) =>
    @jeu\jouer coup
    @selection, @dests, @reserve_selection, @dialogue_choix = nil, nil, nil, nil
    @message = ""
    @dessiner!
    @sauver!
    @jouer_machine!

  .onHold = =>
    @selection, @dests, @reserve_selection = nil, nil, nil
    @vsel = V.selection_depuis_config @victoires
    @demander_victoires!
    true

  .onTapClose = =>
    @sauver!
    UIManager\close @

  .onCloseWidget = =>
    return unless @sprites
    @fermer_adversaire!
    UIManager\close @dialogue_victoires if @dialogue_victoires
    UIManager\close @dialogue_choix if @dialogue_choix
    UIManager\close @dialogue_reserve if @dialogue_reserve
    UIManager\close @menu_dialog if @menu_dialog
    for _, sprite in pairs @sprites
      sprite\free!
    @sprites = {}
    @ges_events = {}
    UIManager\setDirty nil, "full"

  .onShow = =>
    UIManager\setDirty @, -> "ui", @[1].dimen
    unless @reprise or @_demande_faite
      @_demande_faite = true
      @demander_victoires!
    true

  -- ===================== menu =====================
  .show_menu = =>
    UIManager\close @menu_dialog if @menu_dialog
    lignes = {
      {{ text: "Nouvelle partie", callback: ->
        UIManager\close @menu_dialog
        @effacer_sauvegarde!
        @selection, @dests, @reserve_selection = nil, nil, nil
        @vsel = V.selection_depuis_config @victoires
        @demander_victoires!
      }}
      {{ text: "Rapprocher la dernière sauvegarde", callback: ->
        UIManager\close @menu_dialog
        @charger!
      }}
      {{ text: "Règles du jeu", callback: ->
        UIManager\close @menu_dialog
        @show_rules!
      }}
      {{ text: "Fermer", callback: -> UIManager\close @menu_dialog }}
    }
    @menu_dialog = ButtonDialog\new buttons: lignes, modal: true
    UIManager\show @menu_dialog

  .show_rules = =>
    @sauver!
    info = debug.getinfo 1, "S"
    plugin_dir = info.source\match "@(.*/)"
    rules_path = (plugin_dir or "") .. "Rithmomachia.md"
    ReaderUI = require "apps/reader/readerui"
    ReaderUI\showReader rules_path

-- Export de la classe Plateau pour le plugin.
{:Plateau}
