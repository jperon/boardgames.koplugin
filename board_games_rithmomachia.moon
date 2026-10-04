-- module koplugin.Rithmomachia.Main
-- Interface graphique pour la Rithmomachia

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
TopContainer = require "ui/widget/container/topcontainer"
VerticalGroup = require "ui/widget/verticalgroup"
HorizontalGroup = require "ui/widget/horizontalgroup"
RenderText = require "ui/rendertext"
Size = require "ui/size"
TextWidget = require "ui/widget/textwidget"
Button = require "ui/widget/button"
ButtonDialog = require "ui/widget/buttondialog"
ConfirmBox = require "ui/widget/confirmbox"
TextViewer = require "ui/widget/textviewer"
OverlapGroup = require "ui/widget/overlapgroup"
UIManager = require "ui/uimanager"
WidgetContainer = require "ui/widget/container/widgetcontainer"
Tra = require "gettext"
Screen = Device.screen

import ceil, abs, min, floor from math

import insert from table

RithmomachiaJeu = require "rithmomachia"

-- Classes UI pour les pièces (avec Blitbuffer privé)
class UIPiece
  new: (@piece, @u, @font, @drawLineOn, @fillTriangleOn) =>
    @r = floor @u * 0.4
    @size = floor(2 * @r) + 4
    @bb = Blitbuffer.new @size, @size
    @cx = floor @size / 2
    @cy = floor @size / 2
    @orientation = 0 -- 0 = normal (pour Noir), 180 = inversé (pour Blanc)
    @couleur_actuelle = @piece.couleur

    -- Fond selon la couleur de la pièce (sans inversion)
    bg_color = if @piece.couleur == "noir"
      Blitbuffer.COLOR_BLACK
    else
      Blitbuffer.COLOR_WHITE
    @bb\fill bg_color

    @_dessiner_base!
    @_ajouter_texte!

  _dessiner_base: => error "Must implement _dessiner_base"

  _ajouter_texte: =>
    if valeur = @piece\get_valeur!
      text = "#{valeur}"
      fw = floor @u * 0.2
      dx = floor (fw * 0.9 * #text) / 2
      dy = -floor(fw * 1)
      -- Couleur du texte selon la couleur de la pièce
      text_color = if @piece.couleur == "noir"
        Blitbuffer.COLOR_BLACK
      else
        Blitbuffer.COLOR_WHITE
      RenderText\renderUtf8Text @bb, @cx - dx, @cy - dy, @font, text, true, true, text_color

  update_orientation: (target_angle) =>
    if @orientation != target_angle
      @bb\rotate 180 -- On suppose que target_angle est soit 0 soit 180
      @orientation = target_angle

  update_couleur: =>
    -- Note: cette méthode n'est plus nécessaire car les sprites sont créés
    -- avec la bonne couleur dès le départ. Si la couleur change, le sprite
    -- doit être recréé dans le cache (dans Plateau.dessiner)
    @couleur_actuelle = @piece.couleur

  draw: (dest_bb, x, y) =>
    dest_x = x - floor(@size / 2)
    dest_y = y - floor(@size / 2)
    dest_bb\blitFrom @bb, dest_x, dest_y

  free: =>
    @bb\free!

class UIRond extends UIPiece
  _dessiner_base: =>
    -- Couleur de la forme selon la couleur de la pièce
    shape_color = if @piece.couleur == "noir"
      Blitbuffer.COLOR_WHITE
    else
      Blitbuffer.COLOR_BLACK
    @bb\paintCircle @cx, @cy, @r, shape_color
    @bb\paintCircle @cx, @cy, @r, shape_color, 1

class UITriangle extends UIPiece
  _dessiner_base: =>
    -- Couleur de la forme selon la couleur de la pièce
    shape_color = if @piece.couleur == "noir"
      Blitbuffer.COLOR_WHITE
    else
      Blitbuffer.COLOR_BLACK
    @fillTriangleOn @bb, @cx, @cy, @r, shape_color

    x1, y1 = @cx, @cy - @r
    x2, y2 = @cx - @r, @cy + @r
    x3, y3 = @cx + @r, @cy + @r
    @drawLineOn @bb, x1, y1, x2, y2, shape_color, 1
    @drawLineOn @bb, x2, y2, x3, y3, shape_color, 1
    @drawLineOn @bb, x3, y3, x1, y1, shape_color, 1

class UICarre extends UIPiece
  _dessiner_base: =>
    -- Couleur de la forme selon la couleur de la pièce
    shape_color = if @piece.couleur == "noir"
      Blitbuffer.COLOR_WHITE
    else
      Blitbuffer.COLOR_BLACK
    @bb\paintRect @cx - @r, @cy - @r, 2*@r, 2*@r, shape_color

    @bb\paintRect @cx - @r, @cy - @r, 2*@r, 1, shape_color
    @bb\paintRect @cx - @r, @cy + @r, 2*@r + 1, 1, shape_color
    @bb\paintRect @cx - @r, @cy - @r, 1, 2*@r, shape_color
    @bb\paintRect @cx + @r, @cy - @r, 1, 2*@r + 1, shape_color

class UIPyramide extends UIPiece
  _dessiner_base: =>
    -- Couleur de la forme selon la couleur de la pièce
    shape_color = if @piece.couleur == "noir"
      Blitbuffer.COLOR_WHITE
    else
      Blitbuffer.COLOR_BLACK

    for y = @cy - @r, @cy
      progress = (y - (@cy - @r)) / @r
      span_x = floor(@r * progress)
      start_x = @cx - span_x
      width = 2 * span_x
      @bb\paintRect start_x, y, width, 1, shape_color

    @bb\paintRect @cx - @r, @cy, @r*2, @r, shape_color

UI_CLASSES = {
  rond: UIRond
  triangle: UITriangle
  carre: UICarre
  pyramide: UIPyramide
}

Plateau = with InputContainer\extend
  parent: nil
  width: Screen\getWidth!
  height: Screen\getHeight!

  .init = =>
    return unless Device\isTouchDevice!

    @jeu = RithmomachiaJeu!
    @jeu\charger!  -- Charger la partie sauvegardée ou initialiser

    @width = Screen\getWidth!
    @height = Screen\getHeight!
    padding = Size.padding.fullscreen
    avail_w, avail_h = @width - 2*padding, @height - 2*padding

    -- Calcul de la taille de la case (u) pour occuper toute la hauteur
    -- Le plateau fait cols x rows (défini par le jeu)
    cols, rows = @jeu.cols, @jeu.rows
    @u = floor @height / rows

    -- Taille du plateau
    board_w = @u * cols
    board_h = @u * rows

    -- Zone latérale (sidebar)
    sidebar_x = board_w
    sidebar_w = @width - board_w

    -- Offsets (le plateau est en 0,0)
    @off_x = 0
    @off_y = 0

    -- Police pour les numéros (plus petite)
    @font = Font\getFace "scfont", floor @u * 0.2

    -- Création du buffer principal (plein écran)
    @bb = Blitbuffer.new @width, @height

    @image_widget = ImageWidget\new image: @bb

    -- Option pour afficher les coups possibles
    @afficher_coups = false

    -- Dernier événement (texte à afficher)
    @last_event = "Jeu initialisé"

    -- Flag pour tracer le mouvement une seule fois dans capture_apres
    @mouvement_affiche = false

    -- Widget de texte pour les événements (au milieu de la sidebar)
    @event_text_widget = TextWidget\new {
      text: @last_event
      face: Font\getFace("scfont", 16)
      width: sidebar_w - 10
      alignment: "center"
    }

    -- Bouton paramètres
    @settings_button = Button\new {
      text: "⚙"
      text_font_face: "scfont"
      text_font_size: 30
      callback: -> @show_menu!
      bordersize: 0
      padding: 5
    }

    -- Bouton fermer
    @close_button = Button\new {
      text: "✖"
      text_font_face: "scfont"
      text_font_size: 30
      callback: ->
        UIManager\close @
        UIManager\setDirty nil, "full"
      bordersize: 0
      padding: 5
    }

    -- Groupe de boutons avec espacement
    HorizontalSpan = require "ui/widget/horizontalspan"
    buttons_group = HorizontalGroup\new {
      @settings_button
      HorizontalSpan\new { width: 40 }
      @close_button
    }

    -- Layout
    @[1] = FrameContainer\new {
      background: Blitbuffer.COLOR_WHITE
      bordersize: 0
      padding: 0
      OverlapGroup\new {
        -- Couche 1: Image globale (plateau + sidebar dessinés sur @bb)
        CenterContainer\new {
          dimen: Geom\new w: @width, h: @height
          @image_widget
        }
        -- Couche 2: Sidebar content (texte + boutons) centré verticalement
        RightContainer\new {
          dimen: Geom\new w: @width, h: @height
          CenterContainer\new {
            dimen: Geom\new w: sidebar_w, h: @height
            VerticalGroup\new {
              align: "center"
              buttons_group
              FrameContainer\new {
                background: Blitbuffer.COLOR_WHITE
                bordersize: 0
                padding: 5
                @event_text_widget
              }
            }
          }
        }
      }
    }

    -- Gestion des événements
    @ges_events.Tap = {
      GestureRange\new
        ges: "tap"
        range: Geom\new x: 0, y: 0, w: @width, h: @height
    }

    -- Cache des sprites de pièces
    @sprites = {}

    @dessiner!

  .show_menu = =>
    ButtonDialog = require "ui/widget/buttondialog"

    buttons = {
      {
        {
          text: (@afficher_coups and "☑" or "☐") .. " Afficher les coups possibles"
          callback: ->
            @afficher_coups = not @afficher_coups
            @dessiner!
            UIManager\close @menu_dialog
        }
      }
      {
        {
          text: (@jeu.mode_libre and "☑" or "☐") .. " Mode libre (déplacements)"
          callback: ->
            @jeu.mode_libre = not @jeu.mode_libre
            @dessiner!
            UIManager\close @menu_dialog
        }
      }
      {
        {
          text: "⬅ Coup précédent"
          callback: ->
            if @jeu\aller_coup_arriere!
              @dessiner!
              @set_event_text "Retour au coup précédent"
              UIManager\close @menu_dialog
            else
              UIManager\show require("ui/widget/infomessage")\new {
                text: "Aucun coup précédent"
              }
        }
        {
          text: "Coup suivant ➜"
          callback: ->
            if @jeu\aller_coup_avant!
              @dessiner!
              @set_event_text "Avancer au coup suivant"
              UIManager\close @menu_dialog
            else
              UIManager\show require("ui/widget/infomessage")\new {
                text: "Aucun coup suivant"
              }
        }
      }
      {
        {
          text: "Historique"
          callback: ->
            info = @jeu\get_info_historique!
            msg = if info.coup_actuel == 0
              "État initial (0 coups)"
            else
              "Coup #{info.coup_actuel}/#{info.total_coups}"
            UIManager\show require("ui/widget/infomessage")\new {
              text: msg
            }
        }
      }
      {
        {
          text: "Nouvelle partie"
          callback: ->
            UIManager\close @menu_dialog
            confirm = ConfirmBox\new {
              text: "Voulez-vous vraiment commencer une nouvelle partie ?"
              ok_text: "Oui"
              cancel_text: "Non"
              ok_callback: ->
                @jeu\initialiser!
                @jeu\sauvegarder!
                -- Nettoyer le cache des sprites
                for _, sprite in pairs @sprites
                  sprite\free!
                @sprites = {}
                @dessiner!
            }
            UIManager\show confirm
        }
      }
      {
        {
          text: "📖 Règles du jeu"
          callback: ->
            UIManager\close @menu_dialog
            @show_rules!
        }
      }
      {
        {
          text: "Fermer"
          callback: -> UIManager\close @menu_dialog
        }
      }
    }

    @menu_dialog = ButtonDialog\new {
      buttons: buttons
    }
    UIManager\show @menu_dialog
    UIManager\setDirty @menu_dialog, "ui"

  .show_rules = =>
    -- Sauvegarder et fermer le jeu
    @jeu\sauvegarder!
    UIManager\close @

    -- Obtenir le chemin du plugin
    info = debug.getinfo(1, "S")
    plugin_dir = info.source\match("@(.*/)")
    rules_path = plugin_dir .. "Rithmomachia.md"

    -- Vérifier que le fichier existe
    f = io.open rules_path, "r"
    unless f
      UIManager\show require("ui/widget/infomessage")\new {
        text: "Impossible de charger les règles.\nFichier non trouvé: #{rules_path}"
      }
      return
    f\close!

    -- Ouvrir le fichier Markdown avec le lecteur de KOReader
    ReaderUI = require "apps/reader/readerui"
    ReaderUI\showReader rules_path

  .dessiner = =>
    @bb\fill Blitbuffer.COLOR_WHITE
    u = @u
    black = Blitbuffer.COLOR_BLACK

    -- Offset pour le plateau (0 en y maintenant)
    board_offset_y = 0

    -- Dessiner la grille (cols x rows)
    print "Dessiner la grille", @jeu.cols, @jeu.rows
    for x = 1, @jeu.cols
      @bb\paintRect x*u, 0, 1, @jeu.rows*u, black
    for y = 1, @jeu.rows
      @bb\paintRect 0, y*u, @jeu.cols*u, 1, black

    -- Orientation cible : 0 pour Noir (bas), 180 pour Blanc (haut)
    -- Si c'est au tour des Blancs (haut), on inverse pour qu'ils lisent à l'endroit
    target_orientation = @jeu.joueur_actuel == "blanc" and 180 or 0

    -- Dessiner les pièces
    for y = 1, @jeu.rows
      for x = 1, @jeu.cols
        -- Effet damier : une case sur deux légèrement grisée
        if (x + y) % 2 == 0
          @bb\paintRect (x-1)*u + 1, (y-1)*u + 1, u-1, u-1, Blitbuffer.COLOR_GRAY_E

        -- Surbrillance sélection avec couleur différente selon mode
        if @jeu\est_selectionnee {x, y}
          if @jeu.etat == "capture_avant" or @jeu.etat == "capture_apres"
            -- Mode capture: fond gris foncé + bordure noire épaisse
            @bb\paintRect (x-1)*u + 1, (y-1)*u + 1, u-1, u-1, Blitbuffer.COLOR_GRAY_A
            @bb\paintRect (x-1)*u, (y-1)*u, u, 3, Blitbuffer.COLOR_BLACK
            @bb\paintRect (x-1)*u, (y-1)*u, 3, u, Blitbuffer.COLOR_BLACK
            @bb\paintRect (x-1)*u + u - 3, (y-1)*u, 3, u, Blitbuffer.COLOR_BLACK
            @bb\paintRect (x-1)*u, (y-1)*u + u - 3, u, 3, Blitbuffer.COLOR_BLACK
          else
            -- Mode déplacement: fond gris léger + bordure grise fine
            @bb\paintRect (x-1)*u + 1, (y-1)*u + 1, u-1, u-1, Blitbuffer.COLOR_GRAY_E
            @bb\paintRect (x-1)*u, (y-1)*u, u, 2, Blitbuffer.COLOR_GRAY_8
            @bb\paintRect (x-1)*u, (y-1)*u, 2, u, Blitbuffer.COLOR_GRAY_8
            @bb\paintRect (x-1)*u + u - 2, (y-1)*u, 2, u, Blitbuffer.COLOR_GRAY_8
            @bb\paintRect (x-1)*u, (y-1)*u + u - 2, u, 2, Blitbuffer.COLOR_GRAY_8

        -- Griser les cases libérées après enlèvement
        is_libered = false
        for libered_pos in *@jeu.cases_liberees
          if libered_pos[1] == x and libered_pos[2] == y
            @bb\paintRect (x-1)*u + 1, (y-1)*u + 1, u-1, u-1, Blitbuffer.COLOR_GRAY_C
            is_libered = true
            break

        piece = @jeu\get_piece {x, y}
        if piece
          -- Récupérer ou créer le sprite
          sprite = @sprites[piece]
          unless sprite
            ui_class = UI_CLASSES[piece.forme]
            if ui_class
              sprite = ui_class piece, @u, @font, @drawLineOn, @fillTriangleOn
              @sprites[piece] = sprite

          if sprite
            -- Mettre à jour l'état du sprite
            sprite\update_couleur!
            sprite\update_orientation target_orientation

            -- Dessiner sur le plateau
            cx = floor (x-1)*u + u/2
            cy = floor (y-1)*u + u/2
            sprite\draw @bb, cx, cy

    -- Dessiner les coups possibles (si activé)
    if @afficher_coups and @jeu.piece_selectionnee
      -- En mouvement_regulier : si capture avant → réguliers seulement, sinon tous
      coups = if @jeu.etat == "mouvement_regulier"
        if @jeu.a_fait_capture_avant and not @jeu.mode_libre
          @jeu.piece_selectionnee\mouvements_reguliers!
        else
          @jeu.piece_selectionnee\coups_possibles!
      else
        @jeu\coups_possibles {@jeu.piece_selectionnee[1], @jeu.piece_selectionnee[2]}
      for coup in *coups
        {x, y} = coup
        -- Ne dessiner que si la case est libre
        unless @jeu\get_piece {x, y}
          cx = floor (x-1)*u + u/2
          cy = floor (y-1)*u + u/2
          @bb\paintCircle cx, cy, floor(u/6), Blitbuffer.COLOR_GRAY_8

    -- Afficher les victimes possibles (seulement si option activée et en phase de capture)
    if @afficher_coups and (@jeu.etat == "capture_avant" or @jeu.etat == "capture_apres") and @jeu.piece_selectionnee
      victimes = @jeu\get_victimes_adjacentes {@jeu.piece_selectionnee[1], @jeu.piece_selectionnee[2]}
      for victime_info in *victimes
        cx = floor (victime_info.pos[1]-1)*u + u/2
        cy = floor (victime_info.pos[2]-1)*u + u/2

        -- Vérifier si cette victime est sélectionnée pour capture
        is_selected = false
        for v in *@jeu.victimes_selectionnees
          if v.pos[1] == victime_info.pos[1] and v.pos[2] == victime_info.pos[2]
            is_selected = true
            break

        -- Couleur: rouge si sélectionnée, orange sinon
        color = is_selected and Blitbuffer.COLOR_GRAY_8 or Blitbuffer.COLOR_GRAY_7
        @bb\paintCircle cx, cy, floor(u/4), color, 2

    -- Dessiner la réserve (pièces capturées)
    -- Dans la sidebar à droite
    sidebar_x = @jeu.cols * u
    sidebar_w = @width - sidebar_x

    -- Réserve BLANC en haut de la sidebar
    if @jeu.reserve
      if @jeu.reserve["blanc"]
        for i, piece in ipairs @jeu.reserve["blanc"]
          -- Afficher en grille dans la sidebar
          cols_res = floor(sidebar_w / u)
          cols_res = 1 if cols_res < 1

          x_res = ((i - 1) % cols_res)
          y_res = floor((i - 1) / cols_res)

          cx = sidebar_x + x_res * u + u/2
          cy = y_res * u + u/2

          -- Récupérer ou créer le sprite
          sprite = @sprites[piece]
          unless sprite
            ui_class = UI_CLASSES[piece.forme]
            if ui_class
              sprite = ui_class piece, @u, @font, @drawLineOn, @fillTriangleOn
              @sprites[piece] = sprite

          if sprite
            sprite\update_couleur!
            sprite\update_orientation 0
            sprite\draw @bb, cx, cy

      -- Réserve NOIR en bas de la sidebar
      if @jeu.reserve["noir"]
        for i, piece in ipairs @jeu.reserve["noir"]
          cols_res = floor(sidebar_w / u)
          cols_res = 1 if cols_res < 1

          x_res = ((i - 1) % cols_res)
          y_res = floor((i - 1) / cols_res)

          cx = sidebar_x + x_res * u + u/2
          cy = @height - (y_res * u + u/2) - u/2 -- En partant du bas

          sprite = @sprites[piece]
          unless sprite
            ui_class = UI_CLASSES[piece.forme]
            if ui_class
              sprite = ui_class piece, @u, @font, @drawLineOn, @fillTriangleOn
              @sprites[piece] = sprite

          if sprite
            sprite\update_couleur!
            sprite\update_orientation 0
            sprite\draw @bb, cx, cy

    UIManager\setDirty @, -> "ui", @[1].dimen

  .dessiner_piece = (x, y, piece) =>
    u = @u
    cx = floor (x-1)*u + u/2
    cy = floor (y-1)*u + u/2
    r = floor u * 0.4

    -- Créer un blitbuffer temporaire pour la pièce
    piece_size = floor(2 * r) + 4
    piece_bb = Blitbuffer.new piece_size, piece_size
    piece_bb\fill Blitbuffer.COLOR_WHITE

    -- Centre du blitbuffer temporaire
    pcx = floor piece_size / 2
    pcy = floor piece_size / 2

    color = Blitbuffer.COLOR_BLACK

    -- 1. Dessiner la forme avec la classe de rendu appropriée
    rendu = RENDUS[piece.forme]
    if rendu
      if piece.forme == "triangle"
        rendu\dessiner piece_bb, pcx, pcy, r, color, @drawLineOn, @fillTriangleOn
      elseif piece.forme == "pyramide"
        rendu\dessiner piece_bb, pcx, pcy, r, color, @drawLineOn
      else
        rendu\dessiner piece_bb, pcx, pcy, r, color

    -- 2. Inversion des couleurs pour TOUTES les pièces
    piece_bb\invert!

    -- 3. Écriture du texte en noir (pour toutes les pièces)
    if valeur = piece\get_valeur!
      text = "#{valeur}"
      fw = floor @u * 0.2
      dx = floor (fw * 0.9 * #text) / 2
      dy = -floor(fw * 1)
      RenderText\renderUtf8Text piece_bb, pcx - dx, pcy - dy, @font, text, true, Blitbuffer.COLOR_BLACK

    -- 4. Réinversion pour les pièces noires uniquement
    piece_bb\invert! if piece.couleur == "noir"

    -- 5. Rotation selon le joueur actuel
    piece_bb\rotate 180 if @jeu.joueur_actuel ~= "noir"

    -- 6. Copier sur le blitbuffer principal
    dest_x = cx - floor(piece_size / 2)
    dest_y = cy - floor(piece_size / 2)
    @bb\blitFrom piece_bb, dest_x, dest_y

    -- 7. Libérer le blitbuffer temporaire
    piece_bb\free!

  .fillTriangleOn = (bb, cx, cy, r, color) =>
    x1, y1 = cx, cy - r
    x2, y2 = cx - r, cy + r

    for y = y1, y2
      progress = (y - y1) / (y2 - y1)
      span_x = floor(r * progress)
      start_x = cx - span_x
      width = 2 * span_x
      bb\paintRect start_x, y, width, 1, color

  .drawLineOn = (bb, x1, y1, x2, y2, color, width=1) =>
    x1, y1, x2, y2 = floor(x1), floor(y1), floor(x2), floor(y2)
    dx = abs x2 - x1
    dy = abs y2 - y1
    sx = x1 < x2 and 1 or -1
    sy = y1 < y2 and 1 or -1
    err = dx - dy

    iters = 0
    max_iters = 1000
    while iters < max_iters
      iters += 1

      if width == 1
        bb\paintRect x1, y1, 1, 1, color
      else
        offset = floor(width/2)
        bb\paintRect x1 - offset, y1 - offset, width, width, color

      break if x1 == x2 and y1 == y2
      e2 = 2 * err
      if e2 > -dy
        err -= dy
        x1 += sx
      if e2 < dx
        err += dx
        y1 += sy

  .get_piece_from_reserve = (screen_x, screen_y) =>
    -- Détecter si un clic est sur une pièce de réserve et retourner {piece, couleur}
    -- La réserve est maintenant dans la sidebar à droite
    u = @u
    sidebar_x = @jeu.cols * u
    sidebar_w = @width - sidebar_x

    -- Si le clic n'est pas dans la sidebar, retourner nil
    if screen_x < sidebar_x
      return nil

    -- Coordonnées relatives dans la sidebar
    rel_x = screen_x - sidebar_x
    rel_y = screen_y

    -- Calculer la colonne et ligne cliquée dans la grille de réserve
    cols_res = floor(sidebar_w / u)
    cols_res = 1 if cols_res < 1

    col = floor(rel_x / u)
    row = floor(rel_y / u)

    -- Réserve BLANC en haut
    -- On vérifie les premières lignes
    -- Index = row * cols + col + 1
    index_blanc = row * cols_res + col + 1
    if @jeu.reserve["blanc"] and index_blanc <= #@jeu.reserve["blanc"]
      return {piece: @jeu.reserve["blanc"][index_blanc], couleur: "blanc"}

    -- Réserve NOIR en bas
    -- On calcule depuis le bas
    -- Hauteur totale en cases
    total_rows_h = floor(@height / u)
    row_from_bottom = total_rows_h - row - 1

    if row_from_bottom >= 0
      index_noir = row_from_bottom * cols_res + col + 1
      if @jeu.reserve["noir"] and index_noir <= #@jeu.reserve["noir"]
        return {piece: @jeu.reserve["noir"][index_noir], couleur: "noir"}

    nil

  .onTap = (arg, gesture) =>
    -- D'abord tester si c'est un clic en réserve (si en état "selection")
    if @jeu.etat == "selection"
      reserve_info = @get_piece_from_reserve gesture.pos.x, gesture.pos.y
      if reserve_info
        piece = reserve_info.piece
        couleur = reserve_info.couleur
        if couleur == @jeu.joueur_actuel
          @jeu.piece_selectionnee = piece
          @jeu.piece_en_reserve = true
          piece_notation = RithmomachiaJeu.piece_notation piece
          @set_event_text "Réintroduire #{piece_notation} sur première ligne"
        else
          @set_event_text "Ce n'est pas votre pièce!"
        @dessiner!
        return

    -- Offset du plateau dans le buffer (0 maintenant)
    board_offset_y = 0

    -- Convertir les coordonnées écran en coordonnées plateau
    -- Le plateau est collé à gauche (x=0)
    x = ceil gesture.pos.x / @u
    y = ceil gesture.pos.y / @u

    -- Debug: afficher les coordonnées
    print "[TAP] Écran: (#{gesture.pos.x}, #{gesture.pos.y}) Plateau: (x=#{x}, y=#{y})"

    -- Vérifier si le clic est dans les limites du plateau (cols x rows)
    if x < 1 or x > @jeu.cols or y < 1 or y > @jeu.rows
      print "[TAP] Clic hors limites du plateau"
      return

    switch @jeu.etat
      when "selection"
        @handle_selection x, y
      when "capture_avant"
        @handle_capture_avant x, y
      when "choix_depart"
        @handle_choix_depart x, y
      when "mouvement_regulier"
        @handle_mouvement_regulier x, y
      when "capture_apres"
        @handle_capture_apres x, y

  .set_event_text = (event) =>
    @last_event = event
    @event_text_widget\setText event
    print "[RITHMOMACHIE] #{event}"
    UIManager\setDirty @, -> "ui", @[1].dimen

  .handle_selection = (x, y) =>
    -- État normal : sélectionner pièce ou afficher victimes avant capture
    piece = @jeu\get_piece {x, y}

    -- Si une pièce de réserve est déjà sélectionnée, les appuis plateau sont des destinations de réintroduction
    if @jeu.piece_en_reserve
      -- Vérifier si c'est la première ligne du joueur
      couleur = @jeu.joueur_actuel
      if couleur == "blanc" and y != 1
        @set_event_text "Les blancs réintroduisent sur la ligne 1"
        @dessiner!
        return
      if couleur == "noir" and y != @jeu.rows
        @set_event_text "Les noirs réintroduisent sur la ligne #{@jeu.rows}"
        @dessiner!
        return

      -- Essayer de réintroduire la pièce
      if @jeu\introduire_piece_reserve @jeu.piece_selectionnee, {x, y}
        piece_notation = RithmomachiaJeu.piece_notation @jeu.piece_selectionnee
        end_notation = RithmomachiaJeu.pos_to_notation x, y
        @jeu.piece_en_reserve = false
        @mouvement_affiche = false
        print "[RÉINTRODUCTION] #{piece_notation} #{end_notation}"
        @set_event_text "Pièce réintroduite - attendre captures"
        @dessiner!
        return
      else
        @set_event_text "Réintroduction impossible (case occupée)"
        @dessiner!
        return

    if piece and piece.couleur == @jeu.joueur_actuel
      -- Clic sur une pièce alliée : la sélectionner
      if @jeu.piece_selectionnee and @jeu.piece_selectionnee[1] == x and @jeu.piece_selectionnee[2] == y
        @jeu.piece_selectionnee = nil
        @set_event_text "Pièce déselectionnée"
      else
        @jeu.piece_selectionnee = piece
        -- Toujours entrer en mode capture_avant (mode libre)
        @jeu.etat = "capture_avant"
        print "[SELECTION] #{piece\to_s!} - Mode capture libre"
        @set_event_text "Double-clic pour ignorer captures et bouger"
      @dessiner!
      return

    -- Clic sur un coup possible
    if @jeu.piece_selectionnee
      coups = @jeu\coups_possibles {@jeu.piece_selectionnee[1], @jeu.piece_selectionnee[2]}
      for coup in *coups
        if @jeu\est_a coup, x, y
          start_notation = RithmomachiaJeu.pos_to_notation @jeu.piece_selectionnee[1], @jeu.piece_selectionnee[2]
          end_notation = RithmomachiaJeu.pos_to_notation x, y
          @jeu\deplacer {@jeu.piece_selectionnee[1], @jeu.piece_selectionnee[2]}, {x, y}
          @jeu.etat = "capture_apres"
          @mouvement_affiche = false  -- Réinitialiser le flag pour l'affichage dans capture_apres
          print "[MOUVEMENT] #{@jeu.piece_selectionnee\to_s!} #{start_notation}-#{end_notation}"
          @set_event_text "Pièce déplacée"
          @dessiner!
          return

    @set_event_text "Action invalide"
    @dessiner!

  .choisir_capture_pyramide = (piece, x, y, on_capture) =>
    -- Afficher un dialogue pour choisir entre capturer toute la pyramide ou un étage
    ButtonDialog = require "ui/widget/buttondialog"

    buttons = {}

    -- Option 1: Capturer toute la pyramide
    insert buttons, {
      {
        text: "Capturer toute la pyramide"
        callback: ->
          UIManager\close @capture_dialog
          on_capture nil  -- nil = toute la pyramide
      }
    }

    -- Option 2: Capturer un étage spécifique
    if piece.etages
      for i, etage in ipairs piece.etages
        etage_notation = RithmomachiaJeu.piece_notation etage
        insert buttons, {
          {
            text: "Capturer étage #{etage_notation}"
            callback: ->
              UIManager\close @capture_dialog
              on_capture etage
          }
        }

    -- Option 3: Annuler
    insert buttons, {
      {
        text: "Annuler"
        callback: -> UIManager\close @capture_dialog
      }
    }

    @capture_dialog = ButtonDialog\new {
      buttons: buttons
      title: "Choix de capture"
    }
    UIManager\show @capture_dialog
    UIManager\setDirty @capture_dialog, "ui"

  .handle_capture_avant = (x, y) =>
    -- Capture avant mouvement - mode LIBRE (aucune validation)

    -- D'abord, tester si c'est un reclic sur une pièce capturée (pour annuler)
    for i, capture_info in ipairs @jeu.captures_temporaires
      if capture_info.pos[1] == x and capture_info.pos[2] == y
        -- Remettre la pièce en place
        piece = capture_info.piece
        etage_pris = capture_info.etage_pris
        {px, py} = capture_info.pos

        -- Remettre en place
        if etage_pris
          -- C'était un étage d'une pyramide: le remettre dans la liste
          if piece and piece.forme == "pyramide" and piece.etages
            insert piece.etages, etage_pris
            -- Invalider le sprite pour mettre à jour la valeur affichée
            @sprites[piece] = nil
        else
          -- C'était une pièce complète ou pyramide entière: la remettre sur le plateau
          if piece
            @jeu.plateau[py][px] = piece

        -- Retirer de captures temporaires
        table.remove @jeu.captures_temporaires, i

        -- Retirer de la liste des cases grisées
        for j, libered_pos in ipairs @jeu.cases_liberees
          if libered_pos[1] == px and libered_pos[2] == py
            table.remove @jeu.cases_liberees, j
            break

        piece_notation = RithmomachiaJeu.piece_notation piece
        @set_event_text "#{piece_notation} remis en place"
        @dessiner!
        return

    -- Cliquer sur n'importe quelle pièce adverse pour la capturer (pas de vérification)
    piece = @jeu\get_piece {x, y}
    if piece and piece.couleur != @jeu.joueur_actuel

      do_capture = (etage_choisi) ->
        attaquant_notation = RithmomachiaJeu.piece_notation @jeu.piece_selectionnee if @jeu.piece_selectionnee
        victime_notation = RithmomachiaJeu.piece_notation piece
        victime_pos = RithmomachiaJeu.pos_to_notation x, y

        -- Si c'est un étage, on le retire de la pyramide
        if etage_choisi
          -- Trouver et retirer l'étage de la pyramide
          found = false
          for i, e in ipairs piece.etages
            if e == etage_choisi
              table.remove piece.etages, i
              found = true
              break

          if found
            victime_notation = RithmomachiaJeu.piece_notation etage_choisi
            -- Ajouter aux captures temporaires
            insert @jeu.captures_temporaires, {
              pos: {x, y}
              piece: piece  -- On garde la référence à la pyramide mère
              etage_pris: etage_choisi
            }
            -- Invalider le sprite pour mettre à jour la valeur affichée
            @sprites[piece] = nil

            -- Note: On ne retire PAS la pyramide du plateau, ni on ne grise la case
            -- sauf si c'était le dernier étage (mais ici on suppose qu'on capture juste un étage)
            if #piece.etages == 0
               @jeu.plateau[y][x] = nil
               insert @jeu.cases_liberees, {x, y}

        else
          -- Capture complète (ou pièce normale)
          -- Ajouter aux captures temporaires (sans validation)
          insert @jeu.captures_temporaires, {
            pos: {x, y}
            piece: piece
            etage_pris: nil
          }
          -- Retirer du plateau
          @jeu.plateau[y][x] = nil
          -- Griser la case
          insert @jeu.cases_liberees, {x, y}

        -- Marquer qu'une capture avant a été effectuée
        @jeu.a_fait_capture_avant = true

        print "[CAPTURE AVANT] #{attaquant_notation}x#{victime_notation}#{victime_pos}"
        @set_event_text "Pièce capturée (à valider en fin de phase)"
        @dessiner!

      if piece.forme == "pyramide"
        @choisir_capture_pyramide piece, x, y, do_capture
        return
      else
        do_capture nil
        return

    -- Double-clic sur la pièce : valider les captures et passer à la suite
    if x == @jeu.piece_selectionnee[1] and y == @jeu.piece_selectionnee[2]
      -- S'il y a des cases libérées, le joueur doit choisir son point de départ
      if #@jeu.cases_liberees > 0
        @jeu.etat = "choix_depart"
        @set_event_text "Choisissez une case grisée comme point de départ"
      else
        -- Pas de captures avant : mouvement libre (régulier ou irrégulier)
        @jeu.etat = "mouvement_regulier"
        @set_event_text "Déplacement libre (régulier ou irrégulier)"
      @dessiner!
      return

    @dessiner!

  .handle_choix_depart = (x, y) =>
    -- Le joueur doit choisir une case grisée (libérée) comme point de départ

    -- Vérifier si le clic est sur une case libérée
    for i, libered_pos in ipairs @jeu.cases_liberees
      if libered_pos[1] == x and libered_pos[2] == y
        -- Déplacer la pièce sur cette case (sans valider le déplacement final)
        old_x, old_y = @jeu.piece_selectionnee[1], @jeu.piece_selectionnee[2]
        @jeu.plateau[old_y][old_x] = nil
        @jeu.plateau[y][x] = @jeu.piece_selectionnee
        @jeu.piece_selectionnee[1], @jeu.piece_selectionnee[2] = x, y

        -- Retirer cette case des cases libérées (elle est maintenant occupée)
        table.remove @jeu.cases_liberees, i

        -- Passer au mouvement régulier
        @jeu.etat = "mouvement_regulier"
        pos_notation = RithmomachiaJeu.pos_to_notation x, y
        @set_event_text "Départ depuis #{pos_notation} - mouvement régulier"
        @dessiner!
        return

    -- Clic sur une autre case : ignorer
    @set_event_text "Cliquez sur une case grisée!"
    @dessiner!

  .handle_mouvement_regulier = (x, y) =>
    -- Si capture avant effectuée : mouvement régulier uniquement
    -- Sinon : mouvement irrégulier autorisé
    if @jeu.piece_selectionnee
      -- Déterminer les coups autorisés selon les captures avant
      coups = if @jeu.a_fait_capture_avant and not @jeu.mode_libre
        -- Capture avant : uniquement mouvements réguliers
        @jeu.piece_selectionnee\mouvements_reguliers!
      else
        -- Pas de capture avant OU mode libre : tous les mouvements
        @jeu.piece_selectionnee\coups_possibles!

      for coup in *coups
        if @jeu\est_a coup, x, y
          -- Vérifier que la case est libre
          if not @jeu\get_piece {x, y}
            start_notation = RithmomachiaJeu.pos_to_notation @jeu.piece_selectionnee[1], @jeu.piece_selectionnee[2]
            end_notation = RithmomachiaJeu.pos_to_notation x, y
            @jeu\deplacer {@jeu.piece_selectionnee[1], @jeu.piece_selectionnee[2]}, {x, y}

            -- Après déplacement, passer aux captures après
            @jeu.etat = "capture_apres"
            @mouvement_affiche = false
            move_type = @jeu.a_fait_capture_avant and "REGULIER" or "LIBRE"
            print "[MOUVEMENT #{move_type}] #{start_notation}-#{end_notation}"
            @set_event_text "Pièce déplacée - captures après possibles"
            @dessiner!
            return

    -- Clic hors coup valide
    msg = @jeu.a_fait_capture_avant and "Mouvement régulier uniquement!" or "Mouvement invalide!"
    @set_event_text msg
    @dessiner!

  .handle_capture_apres = (x, y) =>
    -- Capture après mouvement - mode LIBRE (aucune validation)

    -- D'abord, tester si c'est un reclic sur une pièce capturée (pour annuler)
    for i, capture_info in ipairs @jeu.captures_temporaires
      if capture_info.pos[1] == x and capture_info.pos[2] == y
        -- Remettre la pièce en place
        piece = capture_info.piece
        etage_pris = capture_info.etage_pris
        {px, py} = capture_info.pos

        -- Remettre en place
        if etage_pris
          -- C'était un étage d'une pyramide: le remettre dans la liste
          if piece and piece.forme == "pyramide" and piece.etages
            insert piece.etages, etage_pris
            -- Invalider le sprite pour mettre à jour la valeur affichée
            @sprites[piece] = nil
        else
          -- C'était une pièce complète ou pyramide entière: la remettre sur le plateau
          if piece
            @jeu.plateau[py][px] = piece

        -- Retirer de captures temporaires
        table.remove @jeu.captures_temporaires, i

        -- Retirer de la liste des cases grisées
        for j, libered_pos in ipairs @jeu.cases_liberees
          if libered_pos[1] == px and libered_pos[2] == py
            table.remove @jeu.cases_liberees, j
            break

        piece_notation = RithmomachiaJeu.piece_notation piece
        @set_event_text "#{piece_notation} remis en place"
        @dessiner!
        return

    -- Au premier appel à handle_capture_apres, afficher le mouvement
    unless @mouvement_affiche
      piece_pos = {@jeu.piece_selectionnee[1], @jeu.piece_selectionnee[2]}
      piece_notation = RithmomachiaJeu.piece_notation @jeu.piece_selectionnee if @jeu.piece_selectionnee
      piece_notation_pos = RithmomachiaJeu.pos_to_notation piece_pos[1], piece_pos[2]
      if piece_notation
        @set_event_text "#{piece_notation}#{piece_notation_pos} - attendre captures"
      @mouvement_affiche = true

    -- Cliquer sur n'importe quelle pièce adverse pour la capturer (pas de vérification)
    piece = @jeu\get_piece {x, y}
    if piece and piece.couleur != @jeu.joueur_actuel

      do_capture = (etage_choisi) ->
        attaquant_notation = RithmomachiaJeu.piece_notation @jeu.piece_selectionnee if @jeu.piece_selectionnee
        victime_notation = RithmomachiaJeu.piece_notation piece
        victime_pos = RithmomachiaJeu.pos_to_notation x, y

        -- Si c'est un étage, on le retire de la pyramide
        if etage_choisi
          -- Trouver et retirer l'étage de la pyramide
          found = false
          for i, e in ipairs piece.etages
            if e == etage_choisi
              table.remove piece.etages, i
              found = true
              break

          if found
            victime_notation = RithmomachiaJeu.piece_notation etage_choisi
            -- Ajouter aux captures temporaires
            insert @jeu.captures_temporaires, {
              pos: {x, y}
              piece: piece  -- On garde la référence à la pyramide mère
              etage_pris: etage_choisi
            }
            -- Invalider le sprite pour mettre à jour la valeur affichée
            @sprites[piece] = nil

            -- Note: On ne retire PAS la pyramide du plateau, ni on ne grise la case
            -- sauf si c'était le dernier étage
            if #piece.etages == 0
               @jeu.plateau[y][x] = nil
               insert @jeu.cases_liberees, {x, y}

        else
          -- Capture complète (ou pièce normale)
          -- Ajouter aux captures temporaires (sans validation)
          insert @jeu.captures_temporaires, {
            pos: {x, y}
            piece: piece
            etage_pris: nil
          }
          -- Retirer du plateau
          @jeu.plateau[y][x] = nil
          -- Griser la case
          insert @jeu.cases_liberees, {x, y}

        print "[CAPTURE APRES] #{attaquant_notation}x#{victime_notation}#{victime_pos}"
        @set_event_text "Pièce capturée (à valider en fin de phase)"
        @dessiner!

      if piece.forme == "pyramide"
        @choisir_capture_pyramide piece, x, y, do_capture
        return
      else
        do_capture nil
        return

    -- Double-clic sur la pièce : finir le tour
    if x == @jeu.piece_selectionnee[1] and y == @jeu.piece_selectionnee[2]
      @jeu\finir_tour!
      @mouvement_affiche = false
      @set_event_text "Tour terminé"
      @dessiner!
      return

    @dessiner!

  .onTapClose = =>
    UIManager\close @

  .onShow = =>
    UIManager\setDirty @, -> "ui", @[1].dimen
    true

-- Export Plateau class for Board Games plugin
{
  :Plateau
}
