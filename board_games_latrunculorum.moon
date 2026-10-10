--[[--
-- Latrunculorum (Ludus Latrunculorum) pour deux joueurs.
-- Interface branchée sur le moteur de règles ai_latrunculorum.moon (SOURCE DE
-- VÉRITÉ, identique pour l'humain et la machine) : sélection + destinations
-- déduites de jeu\coups!, coups joués par jeu\jouer, retrait différé des
-- pièces marquées (jeu\pieces_a_retirer!) dessinées distinctement et retirées
-- au tour de leur propriétaire, enchaînement de sauts, message de fin via
-- jeu\raison_fin!/jeu\vainqueur!.
--
-- La logique de conversion tap→coup, de sélection et le texte d'état sont
-- dans le module pur `Logique` (testé sous LuaJIT) ; le widget Plateau n'est
-- qu'un écran : il interroge l'état du moteur et applique les coups.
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
import open from io
Latrunculorum = require"ai_latrunculorum"
joueurs = {'blancs', 'noirs'}

-- Fichiers dédiés de sauvegarde (format exporter!/importer du moteur, plus la
-- config de partie contre la machine). L'ancien format latrunculorum.moon
-- (DataStorage) n'est plus lu.
CHEMIN_JEU = do
  ok, DataStorage = pcall require, "datastorage"
  ok and "#{DataStorage\getDataDir!}/latrunculorum_machine.sav"
CHEMIN_CONFIG = do
  ok, DataStorage = pcall require, "datastorage"
  ok and "#{DataStorage\getDataDir!}/latrunculorum_config.sav"

-- ---------------------------------------------------------------------------
-- Logique pure (aucune dépendance KOReader) : interaction tap→coup, sélection,
-- enchaînement de sauts, texte d'état. Testée sous LuaJIT.
-- L'état d'interaction `etat` = {jeu, depart (case d'origine), chemin (liste
-- de cases d'arrivée successives, vide au départ)}. `jeu` n'est modifié que
-- par `jouer` (les coups legaux viennent de jeu\coups!, moteur source de
-- vérité).
-- ---------------------------------------------------------------------------
Logique = with {}
  .idx = (x, y) -> (y - 1) * 8 + x

  .nouvelle = (opts={}) ->
    {jeu: Latrunculorum.nouveau(opts), depart: nil, chemin: {}}

  -- Coups de tour partant de la case d'origine sélectionnée.
  .coups_depart = (etat) ->
    d = etat.depart
    return {} unless d
    [c for c in *etat.jeu\coups! when c.type == "tour" and c.depart[1] == d[1] and c.depart[2] == d[2]]

  -- c.chemin commence-t-il par le préfixe donné (vide => vrai) ?
  prefixe = (c, prefixe_) ->
    return false if #c.chemin < #prefixe_
    for k = 1, #prefixe_
      s = c.chemin[k]
      return false unless s[1] == prefixe_[k][1] and s[2] == prefixe_[k][2]
    true

  egal = (a, b) ->
    return false unless #a == #b
    for k = 1, #a
      return false unless a[k][1] == b[k][1] and a[k][2] == b[k][2]
    true

  -- Cases atteignables au prochain pas depuis la sélection courante (pièce au
  -- départ après `chemin`). Distinctes (pas de doublons).
  .destinations = (etat) ->
    res, vu = {}, {}
    for c in *Logique.coups_depart etat
      continue unless prefixe c, etat.chemin
      s = c.chemin[#etat.chemin + 1]
      continue unless s
      k = s[1] * 100 + s[2]
      unless vu[k]
        vu[k] = true
        res[#res + 1] = {s[1], s[2]}
    res

  -- Le coup complet qui correspond exactement à depart + `chemin`, ou nil
  -- si `chemin` est vide (aucun coup à terminer).
  .coup_pour = (etat, chemin) ->
    return nil if #chemin == 0
    for c in *Logique.coups_depart etat
      return c if egal c.chemin, chemin
    nil

  -- Y a-t-il un coup de départ continuant `chemin` (donc un enchaînement plus
  -- long possible) ?
  .suite = (etat, chemin) ->
    for c in *Logique.coups_depart etat
      return true if #c.chemin > #chemin and prefixe c, chemin
    false

  -- Le coup correspondant à la sélection courante (depart + chemin), nil si
  -- chemin vide.
  .coup_chemin = (etat) ->
    Logique.coup_pour etat, etat.chemin

  -- Jouer le coup de la sélection courante (pour terminer un enchaînement).
  .terminer = (etat) ->
    coup = Logique.coup_chemin etat
    if coup
      etat.jeu\jouer coup
      etat.depart, etat.chemin = nil, {}
      return {message: nil, joue: true}
    {message: nil, joue: false}

  -- Centre la sélection sur une pièce du joueur au trait.
  .selectionner = (etat, x, y) ->
    etat.depart = {x, y}
    etat.chemin = {}
    true

  -- Position courante de la pièce sélectionnée (arrivée du dernier pas, sinon
  -- la case d'origine) ; nil sans sélection.
  .position_courante = (etat) ->
    return nil unless etat.depart
    etat.chemin[#etat.chemin] or etat.depart

  -- Tap sur une case (bx, by). Modifie etat (et joue via le moteur le coup
  -- complet quand l'enchaînement est décidé). Renvoie {message, joue}.
  .tap = (etat, bx, by) ->
    jeu = etat.jeu
    if jeu\fin! != nil
      return {message: Logique.etat_texte etat, joue: false}
    if jeu.phase == 1
      for c in *jeu\coups!
        if c.x == bx and c.y == by
          jeu\jouer c
          return {message: nil, joue: true}
      return {message: _("Case occupée ou hors limite."), joue: false}
    -- Phase 2 : sélection de la pièce d'origine.
    unless etat.depart
      if jeu.b[Logique.idx(bx, by)] == jeu.trait
        Logique.selectionner etat, bx, by
        return {message: nil, joue: false}
      if jeu.b[Logique.idx(bx, by)] ~= 0
        return {message: _("Ce n'est pas votre pièce."), joue: false}
      return {message: _("Sélectionnez une de vos pièces."), joue: false}
    -- Une pièce est sélectionnée : est-ce une destination du prochain pas ?
    dests = Logique.destinations etat
    for d in *dests
      if d[1] == bx and d[2] == by
        nouveau = [v for v in *etat.chemin]
        nouveau[#nouveau + 1] = {bx, by}
        if not Logique.suite etat, nouveau
          coup = Logique.coup_pour etat, nouveau
          if coup
            jeu\jouer coup
            etat.depart, etat.chemin = nil, {}
            return {message: nil, joue: true}
        -- enchaînement : on garde la pièce sélectionnée, on propose la suite
        etat.chemin = nouveau
        msg = Logique.suite(etat, nouveau) and _("Enchaînez ou terminez.") or nil
        return {message: msg, joue: false}
    -- Tap sur l'origine : désélectionner.
    if bx == etat.depart[1] and by == etat.depart[2]
      etat.depart, etat.chemin = nil, {}
      return {message: nil, joue: false}
    -- Tap sur la position courante : terminer l'enchaînement en cours.
    cur = etat.chemin[#etat.chemin]
    if cur and cur[1] == bx and cur[2] == by
      coup = Logique.coup_chemin etat
      if coup
        jeu\jouer coup
        etat.depart, etat.chemin = nil, {}
        return {message: nil, joue: true}
    -- Tap sur une autre de ses pièces : re-sélectionner.
    if jeu.b[Logique.idx(bx, by)] == jeu.trait
      Logique.selectionner etat, bx, by
      return {message: nil, joue: false}
    {message: _("Destination invalide."), joue: false}

  compte = (jeu, c) ->
    n = 0
    for i = 1, 64
      n += 1 if jeu.b[i] == c
    n

  .fin_texte = (vainqueur) ->
    if vainqueur == "nul"
      return _("Match nul.")
    if vainqueur == 1
      return _("Les blancs gagnent.")
    _("Les noirs gagnent.")

  -- Texte d'état affiché dans le panneau latéral.
  .etat_texte = (etat) ->
    jeu = etat.jeu
    txt = "Latrunculorum\n"
    f = jeu\fin!
    if f != nil
      return txt .. Logique.fin_texte(jeu\vainqueur!) .. "\n" .. "Fin : #{jeu\raison_fin!}" .. "\n"
    if jeu.phase == 1
      txt ..= "Phase 1 — Pose\n"
      txt ..= "Blancs #{jeu.pp[1]}/20, Noirs #{jeu.pp[2]}/20\n"
      return txt .. "#{joueurs[jeu.trait]} posent.\n"
    txt ..= "Phase 2 — C'est aux #{joueurs[jeu.trait]}.\n"
    txt ..= "Blancs #{compte(jeu, 1)}, Noirs #{compte(jeu, 2)}\n"
    code_ret = jeu.trait + 2
    nb_ret = 0
    for i = 1, 64
      nb_ret += 1 if jeu.b[i] == code_ret
    if nb_ret > 0
      txt ..= "Retirez vos pièces capturées.\n"
    if etat.depart
      cur = Logique.position_courante etat
      txt ..= "Pièce #{cur[1]},#{cur[2]} sélectionnée.\n"
      if #etat.chemin > 0
        txt ..= (Logique.continuable etat) and "Enchaînement en cours. Pour jouer : terminez.\n" or ""
    txt

  .continuable = (etat) ->
    #etat.chemin > 0 and Logique.suite(etat, etat.chemin)

  -- Conversion d'écran (case 1..8) vers coordonnées moteur (x, y) ; retourne
  -- le plateau si l'humain joue les noirs (vue noire).
  .vers_jeu = (cx, cy, retourne) ->
    return {9 - cx, 9 - cy} if retourne
    {cx, cy}

  .vers_ecran = (x, y, retourne) ->
    return {9 - x, 9 - y} if retourne
    {x, y}

Screen = Device.screen

-- ---------------------------------------------------------------------------
-- Widget Plateau (écran) : dessine l'état du moteur et transmet les taps à la
-- Logique.
-- ---------------------------------------------------------------------------
Plateau = with InputContainer\extend
  modal: true
  parent: nil
  width: Screen\getWidth!
  height: Screen\getHeight!

  .init = =>
    return if not Device\isTouchDevice!

    padding = Size.padding.fullscreen
    screen_h, screen_w = Screen\getHeight!, Screen\getWidth!
    vertical = screen_h > screen_w
    size = 0

    if vertical
      size = min(screen_w - 2*padding, (screen_h - 100) - 2*padding)
    else
      size = min(screen_h - 2*padding, (screen_w - 200) - 2*padding)
    u = size/8
    face = Font\getFace "scfont", 24
    bb = Blitbuffer.new size, size
    bb\fill Blitbuffer.COLOR_WHITE

    @ges_events.Tap = {
      GestureRange\new
        ges: "tap"
        range: Geom\new
          x: 0
          y: 0
          w: screen_w
          h: screen_h
    }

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
    @plateau_x, @plateau_y = padding, padding
    @plateau = ImageWidget\new image: bb
    @status = TextBoxWidget\new
      w: size
      :face
      text: "Latrunculorum\n"

    @terminer_btn = Button\new
      text: _("Terminer")
      callback: =>
        Logique.terminer @etat
        @apres_coup!

    new_btn = Button\new
      text: _("Nouveau")
      callback: =>
        @nouvelle_partie!
    close_btn = Button\new
      text: "X"
      callback: -> @onTapClose!

    spacer = WidgetContainer\new dimen: Geom\new(h: 0, w: @padding)

    controls = HorizontalGroup\new{
      @terminer_btn
      spacer
      new_btn
      spacer
      close_btn
    }

    right_content = vertical and HorizontalGroup\new{
      @status
      spacer
      controls
    } or VerticalGroup\new{
      controls
      @status
    }

    main = if vertical
      VerticalGroup\new{
        TopContainer\new{
          dimen: Geom\new h: size, w: screen_w
          @plateau
        }
        CenterContainer\new{
          dimen: Geom\new h: screen_h - size, w: screen_w
          right_content
        }
      }
    else
      HorizontalGroup\new{
        TopContainer\new{
          dimen: Geom\new h: screen_h, w: size
          @plateau
        }
        WidgetContainer\new dimen: Geom\new h: 0, w: 2*@padding
        CenterContainer\new{
          dimen: Geom\new h: screen_h, w: screen_w - size - 4*@padding
          right_content
        }
      }

    @[1] = FrameContainer\new {
      background: Blitbuffer.COLOR_WHITE
      WidgetContainer\new {
        dimen: Geom\new h: screen_h, w: screen_w
        main
      }
    }

    unless @charger_partie!
      @etat = Logique.nouvelle!
      @dialogue_en_attente = true
    @dessinerPieces!

  -- Nouvelle partie (bouton ou hold) : moteur neuf + dialogue de configuration.
  .nouvelle_partie = =>
    @fermer_adversaire!
    @etat = Logique.nouvelle!
    @message_actuel = nil
    @ouvrir_dialogue!
    true

  -- Reprise : recharge le jeu sauvegardé (exporter!) et la config machine, sans
  -- ouvrir le dialogue. Renvoie faux si rien à reprendre.
  .charger_partie = =>
    return false unless CHEMIN_JEU
    f = open CHEMIN_JEU
    return false unless f
    txt = f\read"*a"
    f\close!
    ok = pcall ->
      jeu = Latrunculorum.importer txt
      @etat = {jeu: jeu, depart: nil, chemin: {}}
    return false unless ok
    return false if #@etat.jeu.pile == 0
    @appliquer_config @lire_config!
    true

  -- Ouvre le dialogue commun de nouvelle partie ; repli sans module : deux
  -- joueurs.
  .ouvrir_dialogue = =>
    ok, dlg = pcall require, "dialogue_partie"
    if ok and type(dlg) == "table" and dlg.ouvrir
      self = @
      dlg.ouvrir {
        titre: _"Latrunculorum"
        niveau: @niveau or 5
        machine_possible: true
        rappel: (cfg) -> self\appliquer_config cfg
      }
    else
      @appliquer_config {machine: false, joueur: 1, niveau: @niveau or 5}

  .appliquer_config = (cfg) =>
    cfg or= {}
    @fermer_adversaire!
    @machine = cfg.machine and true or false
    @couleur_humain = cfg.joueur or 1
    @niveau = cfg.niveau or @niveau or 5
    @retourne = @machine and @couleur_humain == 2
    @couleur_machine = @couleur_humain == 1 and 2 or 1
    if @machine
      AdversaireMod = require "adversaire"
      @adversaire = AdversaireMod.nouveau {niveau: @niveau, uim: UIManager}
    @dessinerPieces!
    @sauver_config!
    @jouer_machine!

  .fermer_adversaire = =>
    if @adversaire
      @adversaire\annuler!
      @adversaire\fermer!
      @adversaire = nil

  -- La machine réfléchit si c'est son tour (position = le moteur lui-même).
  .jouer_machine = =>
    return unless @machine and @adversaire
    return if @reflexion
    return unless @etat.jeu.trait == @couleur_machine
    return if @etat.jeu\fin! != nil
    @reflexion = true
    @message_actuel = _"La machine réfléchit…"
    @dessinerPieces!
    @adversaire\reflechir @etat.jeu, (coup) => @reponse_machine coup

  .reponse_machine = (coup) =>
    @reflexion = false
    return unless @machine and @adversaire
    if coup
      @etat.jeu\jouer coup
      @message_actuel = nil
    else
      @message_actuel = _"La machine n'a pas trouvé de coup."
    @apres_coup!

  .sauver = =>
    return unless CHEMIN_JEU
    f = open CHEMIN_JEU, "w"
    return unless f
    f\write @etat.jeu\exporter!
    f\close!

  .sauver_config = =>
    return unless CHEMIN_CONFIG
    f = open CHEMIN_CONFIG, "w"
    return unless f
    f\write "machine #{@machine and 1 or 0}\n"
    f\write "joueur #{@couleur_humain or 1}\n"
    f\write "niveau #{@niveau or 5}\n"
    f\close!

  .lire_config = =>
    return {} unless CHEMIN_CONFIG
    f = open CHEMIN_CONFIG
    return {} unless f
    cfg = {}
    for ligne in f\lines!
      k, v = ligne\match "^(%S+)%s+(%S+)"
      if k == "machine"
        cfg.machine = v == "1"
      elseif k == "joueur"
        cfg.joueur = tonumber v
      elseif k == "niveau"
        cfg.niveau = tonumber v
    f\close!
    cfg

  .apres_coup = =>
    @dessinerPieces!
    @sauver!
    @jouer_machine!

  .dessinerPieces = =>
    bb, u, etat = @bb, @u, @etat
    bb\fill Blitbuffer.COLOR_WHITE
    g = Blitbuffer.COLOR_GRAY
    lg = Blitbuffer.COLOR_DARK_GRAY
    blk = Blitbuffer.COLOR_BLACK
    wht = Blitbuffer.COLOR_WHITE
    jeu = etat.jeu

    -- Damier.
    for sy = 1, 8
      for sx = 1, 8
        {x, y} = Logique.vers_jeu sx, sy, @retourne
        couleur = (x + y) % 2 == 0 and g or lg
        bb\paintRect floor((sx-1)*u), floor((sy-1)*u), floor(u), floor(u), couleur
    -- Grille.
    for i = 0, 8
      bb\paintRect 0, floor(i*u), floor(8*u), 1, blk
      bb\paintRect floor(i*u), 0, 1, floor(8*u), blk

    -- Pièces (codes moteur : 1/2 actives, 3/4 marquées à retirer).
    for x = 1, 8
      for y = 1, 8
        v = jeu.b[Logique.idx(x, y)]
        continue if v == 0
        {sx, sy} = Logique.vers_ecran x, y, @retourne
        cx = floor((sx - 0.5) * u)
        cy = floor((sy - 0.5) * u)
        r = floor(0.34 * u)
        marquee = v == 3 or v == 4
        base = marquee and (v - 2) or v
        rempli = base == 1 and wht or blk
        contour = base == 1 and blk or wht
        color_piece = if marquee then Blitbuffer.COLOR_DARK_GRAY else rempli
        bb\paintCircle cx, cy, r, color_piece
        bb\paintCircle cx, cy, r - 1, contour, nil
        if marquee
          bb\paintRect cx - r, cy - floor(r/6), 2*r, floor(r/3), blk -- barre
          bb\paintRect cx - r, cy + floor(r/6), 2*r, floor(r/3), blk

    -- Surbrillance : position courante sélectionnée, destinations, chemin.
    if etat.depart
      cur = Logique.position_courante etat
      {sx, sy} = Logique.vers_ecran cur[1], cur[2], @retourne
      bb\paintRect floor((sx-1)*u + 2), floor((sy-1)*u + 2), floor(u - 4), floor(u - 4), Blitbuffer.COLOR_GREEN
      for d in *Logique.destinations etat
        {dx, dy} = Logique.vers_ecran d[1], d[2], @retourne
        bb\paintRect floor((dx-1)*u + u/4), floor((dy-1)*u + u/4), floor(u/2), floor(u/2), Blitbuffer.COLOR_GREEN

    @status\setText Logique.etat_texte etat
    if @message_actuel
      @status\setText "#{@status\getText!}#{@message_actuel}\n"
    UIManager\setDirty @, -> "ui", @[1][1].dimen
    true

  .onCloseWidget = =>
    @fermer_adversaire!
    @ges_events = {}
    UIManager\setDirty nil, "full"

  .onHold = =>
    @nouvelle_partie!
    true

  .onTap = (__, g) =>
    if @reflexion
      @message_actuel = _"La machine réfléchit…"
      @dessinerPieces!
      return true
    if @machine and @etat.jeu.trait != @couleur_humain
      @message_actuel = _"C'est à la machine de jouer."
      @dessinerPieces!
      return true
    :x, :y = g.pos
    bx = 1 + floor (x - @plateau_x) / @u
    by = 1 + floor (y - @plateau_y) / @u
    if bx >= 1 and bx <= 8 and by >= 1 and by <= 8
      {ex, ey} = Logique.vers_jeu bx, by, @retourne
      res = Logique.tap @etat, ex, ey
      @message_actuel = res.message
      if res.joue
        @apres_coup!
      elseif res.message
        @dessinerPieces!
    true

  .onShow = =>
    if @plateau.dimen
      @plateau_x = @plateau.dimen.x
      @plateau_y = @plateau.dimen.y
    -- Dialogue ouvert depuis .onShow (le plateau est affiché avant) pour
    -- qu'il ne soit jamais masqué par le plateau (cf. othello).
    if @dialogue_en_attente
      @dialogue_en_attente = nil
      @ouvrir_dialogue!
    UIManager\setDirty @, -> "ui", @[1][1].dimen
    true

  .onTapClose = =>
    @fermer_adversaire!
    @sauver!
    UIManager\close @

-- Export Plateau + Logique (pour tests purs) du plugin Board Games.
{
  :Plateau
  :Logique
}