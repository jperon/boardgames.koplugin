-- board_games_checkers.moon
-- Dames (10×10, règles internationales) et Checkers (8×8, règles américaines),
-- adoptés de la base factorisée bg_plateau.
--
-- DÉCISION UTILISATEUR : le sélecteur de taille (« Dames 10x10 / Checkers
-- 8x8 ») disparaît. Deux variantes INDÉPENDANTES du même `def`, fabriquées
-- par `def_dames taille` : « Checkers » (8×8, nom "checkers") et « Dames »
-- (10×10, nom "dames"). Chacune a ses propres fichiers de sauvegarde
-- (<nom>.sav), de config (<nom>_config.sav) et de réglages. Le plateau est
-- carré (8 ou 10 colonnes). Les deux entrées du menu proviennent de main.moon.
--
-- Ce module ne contient QUE ce qui est propre au jeu : dessin (plateau +
-- pièces, sprites alpha), interaction humaine (sélection / prise), export /
-- import de l'état (pièce active comprise, pour l'annulation et la reprise),
-- position pour le moteur, texte d'état et l'extra « Capture » (l'affichage des
-- coups possibles est une option commune, lue dans ctx.aide).
-- Tout le cycle de vie commun (ouverture, disposition, barre d'icônes, tour
-- de machine, annulation, réglages, sauvegarde/reprise, fermeture) est fourni
-- par `bg_plateau.BasePlateau.etendre def`.
--
-- Anciennes sauvegardes : le format de sauvegarde est celui de
-- `Checkers.serialize` (taille, plateau, trait, sélection, vainqueur, pièce
-- active, parcours, journal, cases prises). Aucune lecture d'un format
-- antérieur : une sauvegarde illisible vaut nouvelle partie.
--
-- Nulles : les règles de « fin de partie égale » FFJD (triple répétition,
-- 25 coups sans pion ni prise, finales de dames) sont suivies par
-- `bg_nulles_dames`, réalimenté à chaque demi-coup puis reconstruit par rejeu
-- du journal après une reprise de sauvegarde.

Blitbuffer = require "ffi/blitbuffer"
Device = require "device"
Screen = Device.screen
UIManager = require "ui/uimanager"
WidgetContainer = require "ui/widget/container/widgetcontainer"
InfoMessage = require "ui/widget/infomessage"
DataStorage = require "datastorage"
import concat from table
import floor from math
CheckersEngine = require "bg_checkers"
Notation = require "bg_notation"
AiCheckers = require "ai_checkers"
Pdn = require "bg_pdn"
{:NullesDames} = require "bg_nulles_dames"
BasePlateau = require("bg_plateau").BasePlateau

-- Trace de journal (logger absent en test pur) ; niveau warn pour apparaître
-- dans le journal de l'émulateur.
trace = (nom, ...) ->
  ok, logger = pcall require, "logger"
  if ok and logger and logger.warn
    logger.warn "TRACE boardgames :", nom, ...
  true

-- Fabrique un `def` pour une variante de taille donnée. Chaque appel crée son
-- propre moteur (fermé par les fonctions du def) et ses propres sprites.
-- L'affichage des coups possibles est désormais une option commune aux jeux
-- (réglage « aide » par joueur, lue dans ctx.aide par `dessiner`).
def_dames = (taille) ->
  nom = if taille == 8 then "checkers" else "dames"
  titre = if taille == 8 then "Checkers (8×8)" else "Dames (10×10)"
  international = taille == 10
  jeu = CheckersEngine {
    board_size: taille
    king_flying: international
    pawn_captures_backward: international
  }

  -- ------------------------------------------------------------------------
  -- Nulles automatiques (règles de la « fin de partie égale » FFJD).
  -- Le suivi (`bg_nulles_dames`) est alimenté après chaque demi-coup. Un
  -- moteur de travail séparé permet de reconstruire le suivi après une reprise
  -- de sauvegarde (le journal seul est persisté).
  -- ------------------------------------------------------------------------
  -- `suivi` est une upvalue : NOUVEAU suivi l'affecte pour tout le def.
  suivi = nil
  nouveau_suivi = ->
    suivi = NullesDames.nouveau_suivi!
    suivi

  moteur_neuf = ->
    CheckersEngine {
      board_size: taille
      king_flying: international
      pawn_captures_backward: international
    }

  -- Enregistre un demi-coup depuis la position `m` et pose `jeu.nulle` si une
  -- règle de nulle s'applique. Une partie déjà GAGNEE (winner) n'est jamais
  -- transformée en nulle : la défaite prime sur l'égalité.
  noter = (m) ->
    return if m.winner
    -- Initialisation paresseuse : le suivi existe dès le premier coup, même si
    -- `nouveau_suivi!` n'a pas encore été appelé.
    suivi or= NullesDames.nouveau_suivi!
    codes = m\codes_du_plateau!
    finale = NullesDames.finale_de_dames NullesDames.materiel codes, taille
    raz = m.compteur_nulle == 0
    suivi\ajouter m\cle_position!, raz, finale
    jeu.nulle = suivi\raison!

  -- Rejoue le journal de `m` sur un moteur neuf pour réalimenter `suivi`.
  -- Utilisé après une reprise de sauvegarde.
  reconstruire_suivi = (m) ->
    nouveau_suivi!
    travail = moteur_neuf!
    travail\reset!
    noter travail
    for coup in *(m.journal or {})
      cases = [c for c in (coup or "")\gmatch "%S+"]
      continue if #cases < 2
      x, y = Notation.case cases[1], taille, taille, false
      continue unless x
      continue unless travail\select_piece x, y
      ok_jouer = true
      for i = 2, #cases
        x, y = Notation.case cases[i], taille, taille, false
        unless x and travail\move x, y
          ok_jouer = false
          break
      break unless ok_jouer
      noter travail

  -- Sprites alpha (BB8A) des pièces et du point de coup, reconstruits quand la
  -- taille de case `u` ou le mode nuit change.
  sprites = nil
  sprite_u = nil
  sprite_nuit = nil
  construire_sprites = (u, nuit) ->
    r = floor(u * 0.4)
    hr = floor(u / 6)
    blanc = Blitbuffer.Color8A(0xFF, 0xFF)
    noir = Blitbuffer.Color8A(0x00, 0xFF)
    nouveau = -> Blitbuffer.new(2 * r + 3, 2 * r + 3, Blitbuffer.TYPE_BB8A)
    p_homme_blanc = nouveau!
    p_homme_blanc\paintCircle(r + 1, r + 1, r, blanc)
    p_homme_blanc\paintCircle(r + 1, r + 1, r, noir, 2)
    p_dame_blanche = nouveau!
    p_dame_blanche\paintCircle(r + 1, r + 1, r, blanc)
    p_dame_blanche\paintCircle(r + 1, r + 1, r, noir, 2)
    p_dame_blanche\paintCircle(r + 1, r + 1, floor(r / 2), noir, 1)
    p_homme_noir = nouveau!
    p_homme_noir\paintCircle(r + 1, r + 1, r, noir)
    p_dame_noire = nouveau!
    p_dame_noire\paintCircle(r + 1, r + 1, r, noir)
    p_dame_noire\paintCircle(r + 1, r + 1, floor(r / 2), blanc, 2)
    point_coup = Blitbuffer.new(2 * hr + 3, 2 * hr + 3, Blitbuffer.TYPE_BB8A)
    point_coup\paintCircle(hr + 1, hr + 1, hr, noir)
    {
      :p_homme_blanc
      :p_dame_blanche
      :p_homme_noir
      :p_dame_noire
      :point_coup
      :r
      :hr
    }

  capturer_ecran = ->
    dossier = "#{DataStorage\getDataDir!}/screenshots"
    os.execute "mkdir -p #{dossier}"
    nom_fichier = "#{dossier}/#{nom}_#{os.date "%Y%m%d_%H%M%S"}.png"
    ok = Screen.bb and Screen.bb\writePNG and Screen.bb\writePNG nom_fichier
    texte = if ok then "Capture enregistrée :\n#{nom_fichier}" else "Erreur capture"
    UIManager\show InfoMessage\new {text: texte, timeout: 3, modal: true}
    true

  -- Instantané complet : c'est l'état sérialisé du moteur (taille, plateau,
  -- trait, sélection, vainqueur, pièce active, parcours, journal).
  exporter = ->
    table.concat jeu\serialize!, "\n"

  importer = (s) ->
    return false unless s and s != ""
    lignes = [l for l in (s .. "\n")\gmatch "([^\n]*)\n"]
    return false if #lignes == 0
    taille_sauv = tonumber lignes[1]
    return false if taille_sauv and taille_sauv != taille
    -- Format etendu uniquement : N + 8 lignes (les cases prises avant le
    -- journal). Aucune lecture d'un format antérieur : une sauvegarde trop
    -- courte est refusée, ce qui vaut nouvelle partie.
    return false if #lignes < taille + 8
    jeu\deserialize lignes
    -- Le journal seul est persisté : on rejoue les coups sur un moteur neuf
    -- pour reconstruire le suivi de nullité (compteur, matériel, clés).
    reconstruire_suivi jeu
    true

  sauver_sauvegarde = ->
    chemin = "#{DataStorage\getDataDir!}/#{nom}.sav"
    if f = io.open chemin, "w"
      f\write exporter!
      f\close!
    true

  charger_sauvegarde = ->
    chemin = "#{DataStorage\getDataDir!}/#{nom}.sav"
    if f = io.open chemin, "r"
      contenu = f\read "*a"
      f\close!
      importer contenu
    true

  def = {
    :nom
    :titre
    colonnes: taille
    lignes: taille

    nouvelle_partie_humaine: ->
      jeu\reset!
      nouveau_suivi!
      noter jeu
      true
    charger_sauvegarde: charger_sauvegarde
    sauver_sauvegarde: sauver_sauvegarde

    exporter: exporter
    importer: importer

    -- Le plateau n'est retourne que pour l'humain qui joue les noirs contre la
    -- machine ; la notation, elle, reste celle du camp des blancs.
    orientation: (cfg) -> cfg.machine and cfg.joueur == 2

    coups: -> [c for c in *jeu.journal]

    -- Rejoue une liste de coups ("c3 e5 g7") depuis la position de depart.
    rejouer: (liste) ->
      jeu\reset!
      nouveau_suivi!
      noter jeu
      for coup in *liste or {}
        cases = [c for c in (coup or "")\gmatch "%S+"]
        return false if #cases < 2
        x, y = Notation.case cases[1], taille, taille, false
        return false unless x
        return false unless jeu\select_piece x, y
        for i = 2, #cases
          x, y = Notation.case cases[i], taille, taille, false
          return false unless x
          return false unless jeu\move x, y
        noter jeu
      true

    noter_dernier: ->
      n = #jeu.journal
      return nil if n == 0
      -- Les camps alternent toujours aux Dames : coup impair = blancs.
      camp = if n % 2 == 1 then "blancs" else "noirs"
      "Dernier coup : #{camp} #{jeu.journal[n]\gsub ' ', '-'}"

    est_finie: -> jeu.winner != nil or jeu.nulle != nil
    -- Resultat d'une partie finie, pour l'archive et l'export PDN. Un camp qui
    -- n'a plus aucun coup legal perd (`bg_checkers` : winner = 3 - trait) ;
    -- à défaut, les règles de nulle FFJD finissent la partie en "1/2-1/2".
    -- Joueur 1 = blancs.
    resultat_partie: ->
      return nil unless jeu.winner or jeu.nulle
      return "1/2-1/2" if jeu.nulle
      if jeu.winner == 1 then "1-0" else "0-1"
    coups_joues: ->
      frais = CheckersEngine {
        board_size: taille
        king_flying: international
        pawn_captures_backward: international
      }
      cur, ref = jeu\serialize!, frais\serialize!
      for i = 2, taille + 1
        return 1 if cur[i] != ref[i]
      return 1 if cur[taille + 2] != ref[taille + 2]
      0

    -- Dessine plateau + pièces dans le tampon (taille de case `u`). Quand le
    -- plateau est retourne, chaque piece, selection ou point de coup passe par
    -- Notation.pivoter ; le damier, lui, se calcule sur les coordonnées
    -- moteur (la rotation de 180° conserve l'alternance des cases sombres).
    dessiner: (bb, u, ctx) ->
      fond = ctx.nuit and Blitbuffer.COLOR_BLACK or Blitbuffer.COLOR_WHITE
      case_sombre = ctx.nuit and Blitbuffer.COLOR_GRAY_5 or Blitbuffer.COLOR_GRAY_9
      bb\fill fond
      if sprite_u != u or sprite_nuit != ctx.nuit
        sprites = construire_sprites u, ctx.nuit
        sprite_u = u
        sprite_nuit = ctx.nuit
      s = sprites
      vers_ecran = (x, y) ->
        if ctx.orientation
          Notation.pivoter x, y, taille, taille
        else
          x, y
      for y = 1, taille
        for x = 1, taille
          if (x + y) % 2 == 1
            ex, ey = vers_ecran x, y
            bb\paintRect (ex - 1) * u, (ey - 1) * u, u, u, case_sombre
      if jeu.selected
        {sx, sy} = jeu.selected
        ex, ey = vers_ecran sx, sy
        bb\paintRect (ex - 1) * u, (ey - 1) * u, u, u, Blitbuffer.COLOR_GRAY_5
      if ctx.aide
        for m in *jeu\get_possible_moves_for_selected!
          {dx, dy} = m.dest
          ex, ey = vers_ecran dx, dy
          cx = floor((ex - 1) * u + u / 2)
          cy = floor((ey - 1) * u + u / 2)
          bb\alphablitFrom s.point_coup, cx - (s.hr + 1), cy - (s.hr + 1)
      for y = 1, taille
        for x = 1, taille
          piece = jeu\get_piece x, y
          if piece
            ex, ey = vers_ecran x, y
            cx = floor((ex - 1) * u + u / 2)
            cy = floor((ey - 1) * u + u / 2)
            sprite = if piece\is_white!
              if piece\is_king! then s.p_dame_blanche else s.p_homme_blanc
            else
              if piece\is_king! then s.p_dame_noire else s.p_homme_noir
            bb\alphablitFrom sprite, cx - (s.r + 1), cy - (s.r + 1)
      true

    -- Interaction humaine : sélection d'une pièce (sans effet de tour, aucune
    -- entrée d'historique) ou coup de prise/déplacement (vrai si la position a
    -- changé). L'instantane d'annulation est poussé par la base AVANT ce tap.
    tap: (x, y) ->
      if jeu\select_piece x, y
        trace nom, ": sélection", x, y
        return false
      if jeu\move x, y
        noter jeu
        trace nom, ": coup", x, y
        return true
      false

    texte_statut: ->
      lignes = {}
      if jeu.nulle
        lignes[#lignes + 1] = "Partie nulle (#{jeu.nulle})."
      elseif jeu.winner
        gagnant = if jeu.winner == 1 then "blancs" else "noirs"
        lignes[#lignes + 1] = "Partie terminée : les #{gagnant} gagnent."
      else
        trait = if jeu.turn == 1 then "blancs" else "noirs"
        lignes[#lignes + 1] = "Trait : #{trait}"
      if jeu.active_piece
        lignes[#lignes + 1] = "Prise multiple en cours…"
      elseif jeu.must_capture
        lignes[#lignes + 1] = "Prise obligatoire."
      lignes

    cote_humain: (cfg) -> jeu.winner == nil and jeu.turn == cfg.joueur
    a_la_machine: (cfg) -> cfg.machine and jeu.winner == nil and jeu.turn == (3 - cfg.joueur)

    position_ia: -> AiCheckers.depuis_jeu jeu
    appliquer_coup_machine: (coup, position) ->
      if coup and position
        clics = position\vers_clics coup
        {dx, dy} = clics[1]
        jeu\select_piece dx, dy
        for i = 2, #clics
          {mx, my} = clics[i]
          jeu\move mx, my
        noter jeu
        trace nom, ": coup machine joué"
        true
      else
        false

    machine_possible: true
    joueur_au_trait: -> jeu.turn

    -- Échange de parties au format PDN. Les deux conversions rejouent la
    -- partie sur un moteur neuf (celui de `bg_pdn`) : la partie en cours n'est
    -- jamais modifiée, ni à l'export ni à l'import.
    formats_echange: ->
      {
        {id: "pdn", extension: "pdn", libelle: "PDN (dames)"}
      }

    convertir_export: (format, partie) ->
      return nil, "format d'échange inconnu : #{format}" if format != "pdn"
      partie = partie or {}
      Pdn.exporter partie.coups or {}, taille, {
        Event: titre
        Date: (if partie.date and partie.date\match "^%d%d%d%d%d%d%d%d%-%d%d%d%d%d%d$" then "#{partie.date\sub 1, 4}.#{partie.date\sub 5, 6}.#{partie.date\sub 7, 8}" elseif partie.date then "????.??.??" else nil)
        White: partie.blancs
        Black: partie.noirs
        Result: partie.resultat
      }

    convertir_import: (format, texte) ->
      return nil, "format d'échange inconnu : #{format}" if format != "pdn"
      lue, err = Pdn.importer texte, taille
      return nil, err if err
      entetes = lue.entetes or {}
      {
        jeu: nom
        date: (if entetes.Date and entetes.Date\match "^%d%d%d%d%.%d%d%.%d%d$" then "#{entetes.Date\sub 1, 4}#{entetes.Date\sub 6, 7}#{entetes.Date\sub 9, 10}-000000" else nil)
        blancs: entetes.White
        noirs: entetes.Black
        resultat: entetes.Result or "*"
        coups: lue.coups
      }

    -- Crochets d'analyse (tâche 20, lot 3) : un coup du MOTEUR rendu dans le
    -- format BRUT du journal (les cases visitées, départ compris, séparées par
    -- une espace — cf. docs/formats.md ; une rafle = un seul coup à 3+ cases).
    coup_vers_brut: (coup, position) ->
      concat [Notation.nom c[1], c[2], taille, false for c in *position\vers_clics coup], " "

    -- Échelle logistique K de l'analyse (wp = 1/(1 + exp(-score/K))) :
    -- CALIBRÉE par mesure — 3 parties machine contre machine (bg_search
    -- niveau 2,evaluation à profondeur 4, graines 20261013/14/15), 90
    -- positions ; médiane de |score| du meilleur coup = 12,0 en Dames 10x10 et
    -- 109,0 en Checkers 8x8. K est cette médiane, arrondie, de sorte que la
    -- position médiane vaille wp ≈ 0,73 (le seuil « position nettement
    -- favorable » de bg_analyse). Les deux variantes n'ont pas la même échelle :
    -- l'évaluation des Dames 10x10 est en points de pion, celle des
    -- Checkers 8x8 en centièmes de pion.
    echelle_analyse: if taille == 10 then 12 else 110
    boutons_extra: {
      {
        icone: "appbar.crop"
        nom: "Capture"
        rappel: -> capturer_ecran!
      }
    }
  }
  -- Le suivi de nullité part de la position de départ.
  nouveau_suivi!
  noter jeu
  def

-- Les deux variantes indépendantes (moteur, sauvegardes et réglages séparés).
PlateauCheckers = BasePlateau.etendre def_dames 8
PlateauDames = BasePlateau.etendre def_dames 10

-- Export pour Board Games (main.moon ouvre directement la bonne variante).
{
  :PlateauCheckers
  :PlateauDames
  :def_dames
}