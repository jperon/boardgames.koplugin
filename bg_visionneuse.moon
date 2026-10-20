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
--     partie : table bg_partie ; `partie.coups` est utilise (coups BRUTS,
--              cf. docs/formats.md) ainsi que `partie.config` (config de la
--              partie ARCHIVEE : taille du Go, terrain/graine/relief…), passee
--              a `def.rejouer` en second argument. La liste est recopiee,
--              jamais modifiee.
--     opts.annotations : (option) fonction (k) -> {texte, classe} ; l'annotation
--              de la position affichee (k = nombre de coups alloues) est ajoutee
--              sous la ligne d'etat. Reserve au Lot 3.
--     opts.analyse : (option) resultat d'analyse (bg_analyse) de la partie :
--              {annotations = <liste Analyse.classer>, domination = <liste
--              [-1,1]>, points = <liste {k, classe}> optionnelle}. Quand il est
--              present, la ligne d'etat porte la CLASSE FRANCAISE du coup
--              affiche (position k, k >= 1 : annotation d'index k, donc a.k =
--              k-1), sa perte et le meilleur coup alternatif ; deux boutons
--              s'ajoutent a la barre (« Courbe » et « Critiques », 7 boutons au
--              lieu de 5) :
--                * « Courbe »  : ecran plein ecran (Courbe.dessiner, bg_courbe)
--                  avec curseur sur la position courante ; un tap sur la courbe
--                  (Courbe.case_depuis_x) saute a la position correspondante
--                  (l'indice du point + 1 : chaque point decrit la position
--                  apres ce nombre de coups) et referme l'ecran ;
--                * « Critiques » : liste paginee (12 lignes au plus, indicateur
--                  « … N autres ») des coups critiques (Analyse.CRITIQUES :
--                  brillant, grand coup, occasion manquee, erreur, gaffe) au
--                  format « 14. blancs — gaffe — d4c5 » ; un tap saute a la
--                  position concernee.
--              Sans opts.analyse, le comportement est INCHANGE (5 boutons).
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
--
-- Avec un resultat d'analyse (opts.analyse), deux boutons s'ajoutent AVANT
-- « Fermer » : « Courbe » (chevron.up) et « Critiques » (appbar.search) — la
-- barre compte alors 7 boutons et Disposition.calculer est appele avec ce
-- nombre (les icones etant plus petites, la taille de case ne change pas).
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
-- Le module bg_courbe rend directement sa table (Courbe.dessiner, …).
Courbe = require "bg_courbe"
-- Libellés français des classes et format de la perte : PARTAGÉS avec le
-- plateau de jeu (bg_plateau, options « Évaluer chaque coup » / « Montrer le
-- meilleur coup »), qui affiche la qualification du dernier coup.
Annotations = require("bg_annotations").Annotations

import floor, max, min from math

-- Les cinq boutons de navigation de la visionneuse, dans l'ordre. Meme forme
-- que les boutons de `Barre.construire` : `Barre.trouver`, `Barre.widget` et
-- `Barre.afficher_nom` les reutilisent tels quels.
BOUTONS = {
  {icone: "chevron.first", nom: "Début", action: "debut"}
  {icone: "chevron.left", nom: "Coup précédent", action: "precedent"}
  {icone: "chevron.right", nom: "Coup suivant", action: "suivant"}
  {icone: "chevron.last", nom: "Fin", action: "fin"}
}

-- Les deux boutons ajoutes quand un resultat d'analyse est fourni. Icones
-- STOCK (resources/icons/mdlight) : une courbe montante pour « Courbe », une
-- loupe pour « Critiques » (les coups a revoir).
BOUTONS_ANALYSE = {
  {icone: "chevron.up", nom: "Courbe", action: "courbe"}
  {icone: "appbar.search", nom: "Critiques", action: "critiques"}
}

FERMER = {icone: "exit", nom: "Fermer", action: "fermer"}

-- Boutons effectifs de la barre : les cinq de navigation, les deux d'analyse si
-- un resultat est fourni, puis « Fermer » en dernier.
boutons = (analyse) ->
  liste = {}
  for b in *BOUTONS
    liste[#liste + 1] = b
  if analyse
    for b in *BOUTONS_ANALYSE
      liste[#liste + 1] = b
  liste[#liste + 1] = FERMER
  liste

-- Description de barre (meme structure que celle rendue par bg_barre) : les
-- rectangles viennent de bg_disposition, les icones de Barre.widget.
construire_barre = (dispo, analyse) ->
  desc = {}
  for i, b in ipairs boutons(analyse)
    desc[i] = {
      icone: b.icone
      nom: b.nom
      action: b.action
      actif: true
      rect: Disposition.bouton_rect dispo, i
    }
  {boutons: desc, disposition: dispo}

-- ---------------------------------------------------------------------------
-- Analyse : classe en français, perte, meilleur coup alternatif, critiques
-- ---------------------------------------------------------------------------
-- Libellés français des classes de bg_analyse (mêmes chaînes que celles du
-- plan, tâche 21) : voir bg_annotations, module partagé avec bg_plateau.
CLASSE_FR = Annotations.CLASSE_FR

-- Camp du joueur qui joue le k-ième coup (k >= 1) : alternance stricte, les
-- blancs commencent. Même règle que `_ligne_coup` pour le coup brut.
PAR_CAMP = {"blancs", "noirs"}

-- Perte écrite à la française : « (0,00) » sans signe lorsqu'elle s'annule,
-- « (−0,12) » avec le signe moins (U+2212) sinon (voir bg_annotations).
nombre_fr = Annotations.nombre_fr

-- Annotation de la position k (k ≥ 1) : c'est l'annotation d'index k, qui porte
-- donc a.k = k-1. Une jeune annotation mal formée donne nil (pas de ligne).
annotation = (analyse, k) ->
  liste = (analyse or {}).annotations or {}
  return nil unless k >= 1 and k <= #liste
  a = liste[k]
  return nil unless type(a) == "table" and a.k == k - 1 and a.classe
  a

-- « classe française (−0,12) — meilleur : coup ». Le meilleur coup alternatif
-- n'est mentionné que s'il diffère du coup réellement joué.
libelle_annotation = (a, camp) ->
  morceaux = {}
  morceaux[#morceaux + 1] = camp if camp
  morceaux[#morceaux + 1] = CLASSE_FR[a.classe] or a.classe
  morceaux[#morceaux + 1] = "(#{nombre_fr a.perte})"
  texte = table.concat morceaux, " "
  if a.meilleur and a.coup and a.meilleur ~= a.coup
    "#{texte} — meilleur : #{a.meilleur}"
  else
    texte

-- Points {k, classe} de la courbe : ceux fournis, sinon dérivés des
-- annotations ({k = a.k + 1, classe = a.classe} — même domaine d'indices que la
-- domination, un point par position évaluée).
points_analyse = (analyse) ->
  return (analyse or {}).points if (analyse or {}).points
  derives = {}
  for a in *((analyse or {}).annotations or {})
    derives[#derives + 1] = {k: (a.k or 0) + 1, classe: a.classe}
  derives

-- moon 0.8 n'a pas d'opérateur `in` : appartenance explicite à une liste.
contient_classe = (liste, valeur) ->
  for _, v in ipairs liste
    return true if v == valeur
  false

-- Lignes « Coups critiques » : « 14. blancs — gaffe — d4c5 », dans l'ordre de
-- la partie. Chaque entrée est {numero_de_coup, texte} où numero_de_coup = a.k + 1
-- (pour sauter à la bonne position quand on clique). Seules les classes
-- d'Analyse.CRITIQUES sont retenues.
critique_lignes = (analyse) ->
  Analyse = require "bg_analyse"
  lignes = {}
  for a in *((analyse or {}).annotations or {})
    continue unless a.classe and a.k and contient_classe(Analyse.CRITIQUES, a.classe)
    -- Numéro du coup = a.k + 1 ; camp par parité du NUMÉRO de coup.
    numero = a.k + 1
    texte = "#{numero}. #{PAR_CAMP[a.k % 2 + 1]} — #{CLASSE_FR[a.classe] or a.classe} — #{a.coup or '?'}"
    lignes[#lignes + 1] = {numero, texte}
  lignes


-- ---------------------------------------------------------------------------
-- Écran « Courbe »
-- ---------------------------------------------------------------------------
-- Plein écran, modal (il s'ouvre depuis la visionneuse, elle-même modale). Le
-- dessin est celui de bg_courbe, dans un tampon de la taille du plateau ; un
-- tap sur la courbe convertit x en indice de point, donc en position (indice +
-- 1 : k coups joués), saute là et referme l'écran.
CourbeEcran = with InputContainer\extend
  modal: true
  -- Nombre de lignes maximum d'un dialogue de KOReader sur un écran de liseuse :
  -- les listes sont paginées au-delà.
  MAX: 12

  .init = =>
    @parent = @parent or @opts and @opts.parent
    @visionneuse = @visionneuse or @opts and @opts.visionneuse
    @largeur = @largeur or 100
    @hauteur = @hauteur or 100
    @fond = @fond or Blitbuffer.COLOR_WHITE
    @domination = @domination or {}
    @points = @points or {}
    @k_courant = @k_courant or 0
    @bb = Blitbuffer.new @largeur, @hauteur
    @bb\fill @fond
    Courbe.dessiner @bb, @largeur, @hauteur, @domination, @points, @k_courant
    @image = ImageWidget\new image: @bb
    @image.overlap_offset = {0, 0}
    -- Gestes ET touche Retour DOIVENT être enregistrés : un widget modal sans
    -- ges_events ne reçoit aucun tap, donc l'écran ne se ferme plus.
    @ges_events = {
      Tap: {GestureRange\new ges: "tap", range: Geom\new x: 0, y: 0, w: Device.screen\getWidth!, h: Device.screen\getHeight!}
    }
    @key_events = {Close: {{"Back"}}}
    @[1] = FrameContainer\new {
      background: @fond
      WidgetContainer\new {
        dimen: Geom\new w: @largeur, h: @hauteur
        @image
      }
    }
    true

  .onTap = (_, g) =>
    pos = g.pos
    x = pos.x or pos[1]
    y = pos.y or pos[2]
    -- Hors de la courbe (ou sans point) : on referme sans sauter.
    if x < 0 or y < 0 or x >= @largeur or y >= @hauteur or #@domination <= 0
      UIManager\close @
      return true
    n = #@domination
    -- Chaque point de la courbe décrit la position après ce nombre de coups :
    -- l'indice 0 est la position après 1 coup.
    k = Courbe.case_depuis_x x, @largeur, n
    v = @visionneuse
    v\_allouer (k + 1) if v
    UIManager\close @
    true

  .onClose = =>
    UIManager\close @
    true

  .onCloseWidget = =>
    true



-- Dialogue paginé des coups critiques. Les lignes sont bornées à
-- CourbeEcran.MAX (12) et le reste est annoncé (« … N autres ») plutôt que de
-- déborder de l'écran. Un tap saute à la position concernée (le numéro de coup
-- affiché EST la position) puis referme la liste.
dialogue_critiques = (v) ->
  ButtonDialog = require "ui/widget/buttondialog"
  MAX = CourbeEcran.MAX
  lignes = {}
  tous = critique_lignes v.analyse
  local dialog
  -- Saut à la position indiquée, puis ferme la liste (qui est modale, donc au-dessus).
  choisir = (numero) ->
    v\_allouer numero
    UIManager\close dialog
  for i = 1, #tous
    break if i > MAX
    entry = tous[i]
    lignes[#lignes + 1] = {{text: entry[2], callback: -> choisir entry[1]}}
  reste = #tous - MAX
  if reste > 0
    lignes[#lignes + 1] = {{text: "… #{reste} autres", callback: ->}}
  dialog = ButtonDialog\new {
    title: "Coups critiques"
    modal: true
    buttons: lignes
  }
  UIManager\show dialog
  dialog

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
    -- Resultat d'analyse (optionnel) : il ajoute deux boutons a la barre.
    @analyse = @opts.analyse
    -- Meme cadre que le plateau (marge, bornes d'icones) : la taille de case
    -- est donc celle du plateau, et les boutons de navigation tiennent dans la
    -- bande libre (7 au lieu de 5 avec l'analyse).
    @marge = @base.marge or 10
    @taille_min_icone = @base.taille_min_icone or 40
    @taille_max_icone = @base.taille_max_icone or Barre.taille_max_icone!
    @disposition = Disposition.calculer {
      ecran_w: @width
      ecran_h: @height
      colonnes: @base.def.colonnes
      lignes: @base.def.lignes
      nb_boutons: #boutons @analyse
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
    @barre = construire_barre @disposition, @analyse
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
  -- La config de la partie ARCHIVEE est passee a `def.rejouer` en second
  -- argument (signature `def.rejouer liste, config` de bg_plateau) : un jeu
  -- qui n'en a pas besoin l'ignore.
  ._allouer = (k) =>
    k = max 0, min @n, k
    coup = if k > 0 then @coups[k] else nil
    unless @base.def.rejouer
      @erreur = "Rejeu coup par coup indisponible pour ce jeu"
      @_maj_barre!
      @texte\setText @statut!
      return false
    liste = [c for i, c in ipairs @coups when i <= k]
    config = @partie.config or {}
    unless @base.def.rejouer liste, config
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
    lignes[#lignes + 1] = if @erreur then @erreur else @_ligne_coup!
    if @opts.annotations
      a = @opts.annotations @k
      if a and a.texte and tostring(a.texte) ~= ""
        lignes[#lignes + 1] = tostring a.texte
    else if @analyse and @k > 0
      a = annotation @analyse, @k
      lignes[#lignes + 1] = libelle_annotation a if a
    entete = @entete!
    lignes[#lignes + 1] = entete if entete ~= ""
    table.concat lignes, "\n"

  -- -- Écran « Courbe » ------------------------------------------------------
  -- Plein écran : la courbe de domination dans un tampon de la taille du
  -- plateau, curseur sur la position courante. Un tap sur la courbe saute à la
  -- position correspondante (l'indice du point + 1) puis referme l'écran.
  -- L'écran ne restitue PAS la partie en cours : ce n'est que le plateau (et sa
  -- propre fermeture) qui le fait (def.importer snap). Restituer ici poserait
  -- @restaure à vrai, bloquant la restitution réelle à la fermeture.
  .ecran_courbe = =>
    analyse = @analyse
    ecran = CourbeEcran\new {
      parent: @
      visionneuse: @
      largeur: @disposition.plateau.w
      hauteur: @disposition.plateau.h
      fond: @_fond!
      domination: analyse.domination or {}
      points: points_analyse analyse
      k_courant: @k - 1
    }
    UIManager\show ecran
    true

  -- -- Écran « Critiques » ---------------------------------------------------
  -- Liste paginée (12 lignes au plus) des coups critiques de la partie ; un tap
  -- sur une ligne referme la liste et saute à la position concernée.
  .ecran_critiques = =>
    ButtonDialog = require "ui/widget/buttondialog"
    dialogue_critiques @
    true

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
      when "courbe" then @ecran_courbe!
      when "critiques" then @ecran_critiques!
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
  Visionneuse: Visionneuse
  ouvrir: Visionneuse.ouvrir
  :CourbeEcran
  :CLASSE_FR
  :annotation
  :libelle_annotation
  :points_analyse
  :critique_lignes
}
