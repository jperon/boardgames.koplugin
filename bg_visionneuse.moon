-- bg_visionneuse.moon
-- Visionneuse : rejeu coup par coup d'une partie ARCHIVEE, dans un widget plein
-- ecran modal, sans jamais toucher a la partie en cours du plateau.
--
-- =========================================================================
-- API
-- =========================================================================
--   Visionneuse.ouvrir base, partie, opts -> widget
--     base   : instance de plateau DEJA ouverte (bg_plateau). On utilise
--              base.def, base.disposition (marge, tailles d'icones), base.u et
--              base\redessiner! ; la visionneuse calcule sa PROPRE disposition
--              (bg_disposition) avec les memes marges et tailles d'icones et le
--              meme nombre de boutons, donc la meme taille de case.
--     partie : table bg_partie ; seul `partie.coups` est utilise (coups BRUTS,
--              cf. docs/formats.md). La liste est recopiee, jamais modifiee.
--     opts.annotations : (option) fonction (k) -> {texte, classe} ; l'annotation
--              de la position affichee (k = nombre de coups alloues) est ajoutee
--              sous la ligne d'etat. Reserve au Lot 3.
--
-- =========================================================================
-- Deroulement
-- =========================================================================
--   * A l'ouverture, l'etat COMPLET de la partie en cours est pris
--     (`snap = base.def.exporter!`). Chaque navigation repart de la position
--     initiale (`base.def.rejouer` avec les k premiers coups de l'archive) :
--     aucun moteur n'est instancie en double, aucune conversion n'est faite.
--   * A la fermeture (bouton « Fermer », fermeture par UIManager, ou coup
--     illegal), `base.def.importer snap` est appele : la partie en cours est
--     EXACTEMENT restituée, puis le plateau est redessine. La restitution est
--     idempotente.
--   * Un coup illegal de l'archive n'est pas une erreur fatale : la position
--     affichee reste celle du dernier coup alloue valide, la ligne d'etat porte
--     un message lisible (« Coup n°3 Illegal : c1 »), et la navigation vers le
--     debut reste possible.
--
-- Barre (icones stock KOReader, resources/icons/mdlight) : Debut
-- (chevron.first), Coup precedent (chevron.left), Coup suivant
-- (chevron.right), Fin (chevron.last), Fermer (exit). Les boutons de bord sont
-- inactifs (grises) : « precedent »/« debut » au coup 0, « suivant »/« fin »
-- a la fin de la partie. Le plateau n'est PAS interactif : un tap hors barre
-- est ignore.
Blitbuffer = require"ffi/blitbuffer"
Device = require"device"
Font = require"ui/font"
FrameContainer = require"ui/widget/container/framecontainer"
Geom = require"ui/geometry"
GestureRange = require"ui/gesturerange"
ImageWidget = require"ui/widget/imagewidget"
InputContainer = require"ui/widget/container/inputcontainer"
OverlapGroup = require"ui/widget/overlapgroup"
TextBoxWidget = require"ui/widget/textboxwidget"
UIManager = require"ui/uimanager"
WidgetContainer = require"ui/widget/container/widgetcontainer"
Barre = require("bg_barre").Barre
Disposition = require("bg_disposition").Disposition

import max, min from math

-- Les cinq boutons de la visionneuse, dans l'ordre. Meme forme que les
-- boutons de `Barre.construire` : `Barre.trouver`, `Barre.widget` et
-- `Barre.afficher_nom` les reutilisent tels quels.
BOUTONS = {
  {icone: "chevron.first", nom: "Début", action: "debut"}
  {icone: "chevron.left", nom: "Coup précédent", action: "precedent"}
  {icone: "chevron.right", nom: "Coup suivant", action: "suivant"}
  {icone: "chevron.last", nom: "Fin", action: "fin"}
  {icone: "exit", nom: "Fermer", action: "fermer"}
}

-- Description de barre (meme structure que celle rendue par bg_barre) : les
-- rectangles viennent de bg_disposition, les icones de Barre.widget.
construire_barre = (dispo) ->
  boutons = {}
  for i, b in ipairs BOUTONS
    boutons[i] = {
      icone: b.icone
      nom: b.nom
      action: b.action
      actif: true
      rect: Disposition.bouton_rect dispo, i
    }
  {boutons: boutons, disposition: dispo}

Visionneuse = with InputContainer\extend
  modal: true
  parent: nil
  -- width/height lus dans init, pas ici : au niveau de la classe ils seraient
  -- évalués une seule fois, au chargement du module, donc figés sur
  -- l'orientation de la première ouverture.

  ._fond = => if Device.screen.night_mode then Blitbuffer.COLOR_BLACK else Blitbuffer.COLOR_WHITE

  -- -- Construction ---------------------------------------------------------
  .init = =>
    @width = Device.screen\getWidth!
    @height = Device.screen\getHeight!
    @opts or= {}
    @base = @base or @opts.base
    @partie = @partie or @opts.partie or {}
    @coups = [c for c in *(@partie.coups or {})]
    @n = #@coups
    @k = 0
    @erreur = nil
    @restaure = false
    -- Instantane de la partie EN COURS : c'est lui qu'on restituera a la
    -- fermeture, quelle qu'en soit la raison.
    @snap = @base.def.exporter!
    -- Meme cadre que le plateau (marge, bornes d'icones) : la taille de case
    -- est donc celle du plateau, et les cinq boutons de navigation tiennent
    -- dans la bande libre.
    @marge = @base.marge or 10
    @taille_min_icone = @base.taille_min_icone or 40
    @taille_max_icone = @base.taille_max_icone or Barre.taille_max_icone!
    @disposition = Disposition.calculer {
      ecran_w: @width
      ecran_h: @height
      colonnes: @base.def.colonnes
      lignes: @base.def.lignes
      nb_boutons: #BOUTONS
      taille_min_icone: @taille_min_icone
      taille_max_icone: @taille_max_icone
      marge: @marge
    }
    @u = @disposition.plateau.u
    p = @disposition.plateau
    @bb = Blitbuffer.new p.w, p.h
    @bb\fill @_fond!
    @plateau_img = ImageWidget\new image: @bb
    @plateau_img.overlap_offset = {p.x, p.y}
    @texte = TextBoxWidget\new {
      width: @disposition.texte.w
      height: @disposition.texte.h > 0 and @disposition.texte.h or nil
      face: Font\getFace("scfont", 20)
      text: ""
    }
    @texte.overlap_offset = {@disposition.texte.x, @disposition.texte.y}
    @barre = construire_barre @disposition
    groupe = OverlapGroup\new {}
    groupe[#groupe + 1] = @plateau_img
    groupe[#groupe + 1] = @texte
    groupe[#groupe + 1] = Barre.widget @barre
    @groupe = groupe
    @[1] = FrameContainer\new {
      background: @_fond!
      WidgetContainer\new {
        dimen: Geom\new w: @width, h: @height
        groupe
      }
    }
    @init_gestes!
    @_allouer 0
    @

  -- -- Barre tactile : un tap et un appui long par bouton ; AUCUNE zone sur le
  -- plateau (aucune interaction de jeu n'est possible depuis la visionneuse).
  .init_gestes = =>
    @ges_events = {Tap: {}, Hold: {}}
    for b in *@barre.boutons
      r = b.rect
      @ges_events.Tap[#@ges_events.Tap + 1] = GestureRange\new ges: "tap", range: Geom\new x: r.x, y: r.y, w: r.w, h: r.h
      @ges_events.Hold[#@ges_events.Hold + 1] = GestureRange\new ges: "hold", range: Geom\new x: r.x, y: r.y, w: r.w, h: r.h
    true

  -- -- Navigation -----------------------------------------------------------
  -- Alloue les k premiers coups de l'archive (0 <= k <= n) : repart de la
  -- position initiale puis rejeu. Renvoie faux au premier coup illegal, sans
  -- changer la position affichee (l'erreur est alors memorisee).
  ._allouer = (k) =>
    k = max 0, min @n, k
    coup = if k > 0 then @coups[k] else nil
    unless @base.def.rejouer
      @erreur = "Rejeu coup par coup indisponible pour ce jeu"
      @_maj_barre!
      @texte\setText @statut!
      return false
    liste = [c for i, c in ipairs @coups when i <= k]
    unless @base.def.rejouer liste
      -- Le rejeu a échoué : le moteur est peut-être dans un état intermédiaire.
      -- On ne REDESSINE donc pas — le tampon conserve l'image de k — et
      -- @k reste sur le dernier coup valide ; seul le texte change.
      @erreur = "Coup n°#{k} illégal : #{coup}"
      @_maj_barre!
      @texte\setText @statut!
      return false
    @k = k
    @erreur = nil
    @_maj_barre!
    @_position!
    true

  .debut = => @_allouer 0
  .fin = => @_allouer @n
  .precedent = => @_allouer @k - 1
  .suivant = => @_allouer @k + 1

  -- -- Rendu ----------------------------------------------------------------
  -- Meme contexte que le plateau : nuit, orientation d'affichage du plateau en
  -- cours, taille de case. L'aide « mouvements possibles » n'a pas de sens
  -- dans une visionneuse : desactivee.
  .ctx = =>
    {nuit: Device.screen.night_mode, orientation: @base.orien and true or false, u: @u, aide: false}

  ._position = =>
    @base.def.dessiner @bb, @u, @ctx!
    @texte\setText @statut!
    UIManager\setDirty @, -> "ui", @[1][1].dimen
    true

  -- Grise les boutons de bord : impossible de revenir en arriere depuis le
  -- premier coup, ni d'avancer depuis le dernier.
  ._maj_barre = =>
    for b in *@barre.boutons
      actif = true
      switch b.action
        when "debut", "precedent" then actif = @k > 0
        when "suivant", "fin" then actif = @k < @n
      b.actif = actif
      b.dim = not actif
      b.icone_widget.dim = b.dim if b.icone_widget
    true

  -- Premiere ligne : la partie elle-meme (date, joueurs, resultat).
  .entete = =>
    p = @partie
    morceaux = {}
    morceaux[#morceaux + 1] = p.date if p.date
    acteurs = {}
    acteurs[#acteurs + 1] = p.blancs if p.blancs
    acteurs[#acteurs + 1] = p.noirs if p.noirs
    if #acteurs > 0
      morceaux[#morceaux + 1] = "#{table.concat acteurs, ' – '} (#{p.resultat or '*'})"
    table.concat morceaux, "  "

  -- Ligne « Coup k / N : camp coup ». Le libelle du coup est celui du JEU
  -- (`def.noter_dernier!`, dont on retire le préfixe « Dernier coup : ») ;
  -- sans crochet, on retombe sur le coup brut et le camp par parite.
  ._ligne_coup = =>
    if @k == 0
      return "Position initiale (0 / #{@n})"
    detail = nil
    if @base.def.noter_dernier
      texte = @base.def.noter_dernier!
      detail = texte and texte\match "^.-:%s*(.+)$"
    detail or= "#{@k % 2 == 1 and 'blancs' or 'noirs'} #{@coups[@k]}"
    "Coup #{@k} / #{@n} : #{detail}"

  .statut = =>
    lignes = {}
    entete = @entete!
    lignes[#lignes + 1] = entete if entete ~= ""
    lignes[#lignes + 1] = if @erreur then @erreur else @_ligne_coup!
    if @opts.annotations
      a = @opts.annotations @k
      if a and a.texte and tostring(a.texte) ~= ""
        lignes[#lignes + 1] = tostring a.texte
    table.concat lignes, "\n"

  -- -- Interaction ----------------------------------------------------------
  .onTap = (_, g) =>
    pos = g.pos
    x = pos.x or pos[1]
    y = pos.y or pos[2]
    b = Barre.trouver @barre, x, y
    return true unless b and b.actif
    switch b.action
      when "debut" then @debut!
      when "precedent" then @precedent!
      when "suivant" then @suivant!
      when "fin" then @fin!
      when "fermer" then @fermer!
    true

  .onHold = (_, g) =>
    pos = g.pos
    b = Barre.trouver @barre, (pos.x or pos[1]), (pos.y or pos[2])
    Barre.afficher_nom b.nom if b
    true

  -- -- Fermeture ------------------------------------------------------------
  -- Restitue la partie en cours ET redessine le plateau. Appele par « Fermer »
  -- comme par `onCloseWidget` ; idempotent.
  ._restaurer = =>
    return true if @restaure
    @restaure = true
    @base.def.importer @snap if @snap and @base.def.importer
    @base\redessiner! if @base.redessiner
    true

  .fermer = =>
    @_restaurer!
    UIManager\close @
    true

  .onShow = =>
    UIManager\setDirty @, -> "ui", @[1] and @[1][1] and @[1][1].dimen
    true

  .onCloseWidget = =>
    @_restaurer!
    @ges_events = {}
    UIManager\setDirty nil, "full"
    true

  -- Changement de taille d'écran (orientation) pendant que la visionneuse est
  -- ouverte : on relit la taille, on recalcule la disposition, les zones
  -- tactiles et on redessine la position courante. Même contrat que celui de
  -- KOReader (InputDialog:onSetRotationMode -> reinit) : vrai pour stopper la
  -- propagation de l'événement.
  .onSetRotationMode = (mode) =>
    return false if not mode
    @width = Device.screen\getWidth!
    @height = Device.screen\getHeight!
    @disposition = Disposition.calculer {
      ecran_w: @width
      ecran_h: @height
      colonnes: @base.def.colonnes
      lignes: @base.def.lignes
      nb_boutons: #BOUTONS
      taille_min_icone: @taille_min_icone
      taille_max_icone: @taille_max_icone
      marge: @marge
    }
    @u = @disposition.plateau.u
    p = @disposition.plateau
    @bb = Blitbuffer.new p.w, p.h
    @bb\fill @_fond!
    @plateau_img = ImageWidget\new image: @bb
    @plateau_img.overlap_offset = {p.x, p.y}
    @texte = TextBoxWidget\new {
      width: @disposition.texte.w
      height: @disposition.texte.h > 0 and @disposition.texte.h or nil
      face: Font\getFace("scfont", 20)
      text: ""
    }
    @texte.overlap_offset = {@disposition.texte.x, @disposition.texte.y}
    @barre = construire_barre @disposition
    groupe = OverlapGroup\new {}
    groupe[#groupe + 1] = @plateau_img
    groupe[#groupe + 1] = @texte
    groupe[#groupe + 1] = Barre.widget @barre
    @groupe = groupe
    @[1] = FrameContainer\new {
      background: @_fond!
      WidgetContainer\new {
        dimen: Geom\new w: @width, h: @height
        groupe
      }
    }
    @init_gestes!
    @_maj_barre!
    @_position!
    true

-- Ouvre la visionneuse sur `partie` (table bg_partie) et rend le widget :
-- l'appelant peut ainsi le fermer programmatiquement.
Visionneuse.ouvrir = (base, partie, opts={}) ->
  v = Visionneuse\new {base: base, partie: partie, opts: opts or {}}
  UIManager\show v
  v

{
  :Visionneuse
}
