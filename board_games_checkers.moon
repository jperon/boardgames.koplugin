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
-- Anciennes sauvegardes : l'ancien fichier checkers_game.sav contenait la
-- taille de la partie en première ligne. À la première ouverture d'une
-- variante, si <nom>.sav n'existe pas et que checkers_game.sav porte la taille
-- de la variante, il est migré vers <nom>.sav (taille 8 -> « checkers »,
-- taille 10 -> « dames ») sans rien perdre. Le format du fichier de partie est
-- l'ancien sérialisé (taille, plateau, tour, sélection, vainqueur, affichage
-- des coups) AUQUEL on ajoute une ligne finale pour la pièce active (enchaînement
-- de prises) : l'ancien fichier, sans cette ligne, se lit toujours.

Blitbuffer = require "ffi/blitbuffer"
Device = require "device"
Screen = Device.screen
UIManager = require "ui/uimanager"
WidgetContainer = require "ui/widget/container/widgetcontainer"
InfoMessage = require "ui/widget/infomessage"
DataStorage = require "datastorage"
import floor from math
CheckersEngine = require "bg_checkers"
AiCheckers = require "ai_checkers"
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

  -- Instantané complet : taille, plateau, tour, sélection, vainqueur,
  -- place de l'ancien champ « affiche_coups » (écrit « 0 », ignoré à la
  -- lecture : l'option vient du réglage commun), pièce active (prises).
  exporter = ->
    lignes = jeu\serialize!
    -- Champ « affiche_coups » conservé pour la COMPATIBILITE du format de
    -- sauvegarde : toujours écrit, jamais lu (l'option vient de ctx.aide).
    lignes[#lignes + 1] = "0"
    ap = jeu.active_piece
    lignes[#lignes + 1] = if ap then "#{ap[1]},#{ap[2]}" else ""
    table.concat lignes, "\n"

  importer = (s) ->
    return false unless s and s != ""
    lignes = [l for l in (s .. "\n")\gmatch "([^\n]*)\n"]
    return false if #lignes == 0
    taille_sauv = tonumber lignes[1]
    return false if taille_sauv and taille_sauv != taille
    jeu\deserialize lignes
    -- L'ancien champ « affiche_coups » (ligne taille + 5) est ignore.
    chaine_active = lignes[taille + 6]
    jeu.active_piece = nil
    if chaine_active and chaine_active != ""
      xs, ys = chaine_active\match "^([%d]+),([%d]+)$"
      jeu.active_piece = jeu\get_piece tonumber(xs), tonumber(ys) if xs
    jeu\calculate_valid_moves!
    jeu.selected = jeu.active_piece if jeu.active_piece
    true

  sauver_sauvegarde = ->
    chemin = "#{DataStorage\getDataDir!}/#{nom}.sav"
    if f = io.open chemin, "w"
      f\write exporter!
      f\close!
    true

  -- Migration : à la première ouverture, l'ancien checkers_game.sav (avec la
  -- taille en première ligne) est repris pour la bonne variante.
  migrer_ancienne = ->
    vieux = "#{DataStorage\getDataDir!}/checkers_game.sav"
    f = io.open vieux, "r"
    if f
      contenu = f\read "*a"
      f\close!
      premiere = contenu\match "^([%d]+)"
      if tonumber(premiere) == taille
        if importer contenu
          sauver_sauvegarde!
          trace nom, ": migration depuis checkers_game.sav"
          true

  charger_sauvegarde = ->
    chemin = "#{DataStorage\getDataDir!}/#{nom}.sav"
    if f = io.open chemin, "r"
      contenu = f\read "*a"
      f\close!
      importer contenu
    else
      migrer_ancienne!
    true

  def = {
    :nom
    :titre
    colonnes: taille
    lignes: taille

    nouvelle_partie_humaine: -> jeu\reset!
    charger_sauvegarde: charger_sauvegarde
    sauver_sauvegarde: sauver_sauvegarde

    exporter: exporter
    importer: importer

    est_finie: -> jeu.winner != nil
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

    -- Dessine plateau + pièces dans le tampon (taille de case `u`).
    dessiner: (bb, u, ctx) ->
      fond = ctx.nuit and Blitbuffer.COLOR_BLACK or Blitbuffer.COLOR_WHITE
      case_sombre = ctx.nuit and Blitbuffer.COLOR_GRAY_5 or Blitbuffer.COLOR_GRAY_9
      bb\fill fond
      if sprite_u != u or sprite_nuit != ctx.nuit
        sprites = construire_sprites u, ctx.nuit
        sprite_u = u
        sprite_nuit = ctx.nuit
      s = sprites
      for y = 1, taille
        for x = 1, taille
          if (x + y) % 2 == 1
            bb\paintRect (x - 1) * u, (y - 1) * u, u, u, case_sombre
      if jeu.selected
        {sx, sy} = jeu.selected
        bb\paintRect (sx - 1) * u, (sy - 1) * u, u, u, Blitbuffer.COLOR_GRAY_5
      if ctx.aide
        for m in *jeu\get_possible_moves_for_selected!
          {dx, dy} = m.dest
          cx = floor((dx - 1) * u + u / 2)
          cy = floor((dy - 1) * u + u / 2)
          bb\alphablitFrom s.point_coup, cx - (s.hr + 1), cy - (s.hr + 1)
      for y = 1, taille
        for x = 1, taille
          piece = jeu\get_piece x, y
          if piece
            cx = floor((x - 1) * u + u / 2)
            cy = floor((y - 1) * u + u / 2)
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
        trace nom, ": coup", x, y
        return true
      false

    texte_statut: ->
      lignes = {}
      if jeu.winner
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
        trace nom, ": coup machine joué"
        true
      else
        false

    machine_possible: true
    joueur_au_trait: -> jeu.turn
    boutons_extra: {
      {
        icone: "appbar.crop"
        nom: "Capture"
        rappel: -> capturer_ecran!
      }
    }
  }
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