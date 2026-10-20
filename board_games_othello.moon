-- board_games_othello.moon
-- Othello, adopte de la base factorisee bg_plateau.
--
-- Ce module ne contient plus QUE ce qui est propre a l'othello : regles
-- d'affichage (dessin), interaction (tap -> placer un pion), export/import
-- des instantanes, position pour l'IA et texte d'etat. Tout le cycle de vie
-- commun (ouverture, disposition, barre d'icones, tour de machine,
-- annulation, reglages, sauvegarde/reprise, fermeture) est fourni par
-- `bg_plateau.BasePlateau.etendre def`.
--
-- L'othello tient un journal des coups (case jouee + camp) : il est expose au
-- contrat commun par `coups`, `rejouer` et `noter_dernier`, et il entre dans
-- l'instantane d'annulation et dans le .sav (ligne 2). Pas d'orientation : le
-- plateau n'est jamais retourne. Aucune compatibilite avec les anciennes
-- sauvegardes : le format du .sav a change.

Blitbuffer = require"ffi/blitbuffer"
Device = require"device"
Dispatcher = require"dispatcher"
import floor, max, min from math
import concat from table
InputContainer = require"ui/widget/container/inputcontainer"
UIManager = require"ui/uimanager"
WidgetContainer = require"ui/widget/container/widgetcontainer"
_ = require"gettext"
jeu = require"bg_othello"
joueurs = {'blancs', 'noirs'}
BasePlateau = require("bg_plateau").BasePlateau
Notation = require "bg_notation"
F5 = require "bg_f5"
Partie = require "bg_partie"

-- Rejoue une liste de noms de cases depuis la position initiale, en gerant les
-- passages automatiques. Renvoie vrai, ou nil et une erreur lisible situant le
-- coup fautif. Utilise par `def.rejouer` et par la verification de legalite de
-- `def.convertir_import` (toujours sur une copie : l'appelant restaure).
rejouer_coups = (liste) ->
  jeu\commencer!
  for i, nom in ipairs liste
    x, y = Notation.case nom, 8, 8, true
    return nil, "nom de case invalide : #{nom}" unless x
    jeu\passer! unless jeu\coup_possible!
    unless jeu\verifier_coup x, y
      return nil, "coup illégal n°#{i} : #{nom}"
    jeu\placer x, y
  true, nil

-- Instantane complet (tour + journal + plateau), pour l'annulation. Le
-- journal est la ligne 2 ; aucun ancien format n'est lu. Ce sont des fonctions
-- de module, et non des entrees de `def` : une closure ne peut pas se
-- refermer sur la table qu'elle construit.
exporter = -> "#{jeu.joueur}\n#{jeu\texte_journal!}\n#{jeu\afficher!}"

importer = (s) ->
  if s
    tete, journal, corps = s\match "^([^\n]*)\n([^\n]*)\n(.*)$"
    if tete and journal and corps
      jeu.joueur = tonumber tete
      jeu\lire_journal journal
      jeu.plateau = [ [ tonumber(ligne\sub i, i) for i = 1, #ligne] for ligne in corps\gmatch "[^\n]+" ]
      true
    else
      false
  else
    false

def = {
  nom: "othello"
  titre: "Othello"
  colonnes: 8
  lignes: 8

  nouvelle_partie_humaine: -> jeu\commencer!
  charger_sauvegarde: -> jeu\charger!
  sauver_sauvegarde: -> jeu\sauver!

  exporter: -> exporter!
  importer: (s) -> importer s

  -- Journal des coups (noms de cases, rangee = y) expose au contrat commun.
  coups: -> jeu\coups!
  rejouer: (liste) ->
    ok = rejouer_coups liste
    ok or false

  -- Format d'echange : la suite `f5d6c3…` (seul standard de l'othello).
  formats_echange: ->
    {{id: "f5", extension: "txt", libelle: "Suite de coups (f5d6…)"}}
  convertir_export: (format, partie) ->
    return nil, "format inconnu : #{format}" unless format == "f5"
    F5.exporter partie.coups
  -- La legaleite est verifiee en rejouant la suite depuis la position initiale,
  -- sur une COPIE : l'instantane pris avant est toujours restaure, la partie en
  -- cours ne change donc jamais. Les passages automatiques sont geres par
  -- `rejouer_coups` et ne laissent pas de trace dans le journal.
  convertir_import: (format, texte) ->
    return nil, "format inconnu : #{format}" unless format == "f5"
    coups, erreur = F5.importer texte
    return nil, erreur unless coups
    aide = exporter!
    ok, erreur = rejouer_coups coups
    importer aide
    return nil, erreur unless ok
    Partie.nouvelle {jeu: "othello", coups: coups, resultat: "*", config: {}}
  noter_dernier: ->
    return nil unless #jeu.journal > 0
    Notation.ligne_dernier_coup "#{joueurs[jeu.camps[#jeu.camps]]} #{jeu.journal[#jeu.journal]}"

  est_finie: -> (select 2, jeu\coup_possible!)
  resultat_partie: ->
    return nil unless (select 2, jeu\coup_possible!)
    {b, n} = jeu\scores!
    if b > n then "1-0" elseif b < n then "0-1" else "1/2-1/2"
  coups_joues: ->
    n = 0
    for ligne in *jeu.plateau
      for cellule in *ligne
        n += 1 if cellule ~= 0
    max 0, n - 4

  -- Dessine plateau + pions dans le tampon.
  dessiner: (bb, u, ctx) ->
    blanc = ctx.nuit and Blitbuffer.COLOR_BLACK or Blitbuffer.COLOR_WHITE
    pion = ctx.nuit and Blitbuffer.COLOR_WHITE or Blitbuffer.COLOR_BLACK
    bb\fill blanc
    for y, ligne in ipairs jeu.plateau
      for x, cellule in ipairs ligne
        if cellule ~= 0
          plein = (ctx.nuit and cellule == 2) or (not ctx.nuit and cellule == 1)
          bb\paintCircle floor((x - .5) * u), floor((y - .5) * u), floor(.3 * u), pion, plein and 1 or nil
    bw, bh = bb\getWidth!, bb\getHeight!
    -- Cases ou le joueur au trait peut poser : un petit point plein, couleur
    -- inversee du fond (comme les pions), SEULEMENT si l'option « afficher les
    -- mouvements possibles » est activee pour ce joueur.
    if ctx.aide
      for y = 1, #jeu.plateau
        for x = 1, #jeu.plateau[y]
          if jeu.plateau[y][x] == 0 and jeu\verifier_coup x, y
            bb\paintCircle floor((x - .5) * u), floor((y - .5) * u), floor(u / 8), pion, 1
    for i = 0, 8
      bb\paintRect min(floor(i * u), bw - 1), 0, 1, bh, pion
      bb\paintRect 0, min(floor(i * u), bh - 1), bw, 1, pion

  -- Interaction humaine : placer un pion ; vrai si un coup a ete joue.
  tap: (x, y) ->
    if jeu\verifier_coup x, y
      jeu\placer x, y
      true
    else
      false

  -- Texte d'etat (coups, passe, fin de partie).
  texte_statut: ->
    {b, n} = jeu\scores!
    coup_possible, fini = jeu\coup_possible!
    texte = {}
    if not fini
      unless coup_possible
        texte[#texte + 1] = "Les #{joueurs[jeu.joueur]} passent."
        jeu\passer!
        coup_possible, fini = jeu\coup_possible!
    if fini
      vainqueurs = b > n and "blancs" or b < n and "noirs"
      texte[#texte + 1] = if vainqueurs then "Les #{vainqueurs} gagnent." else "Match nul."
    else
      texte[#texte + 1] = "Les #{joueurs[jeu.joueur]} jouent."
    lignes = {
      "#{b} blanc#{b > 1 and 's' or ''}"
      "#{n} noir#{n > 1 and 's' or ''}"
    }
    for l in *texte
      lignes[#lignes + 1] = l
    lignes

  -- Joueur au trait : c'est lui que concernent les marques de coups possibles.
  joueur_au_trait: -> jeu.joueur

  cote_humain: (cfg) -> jeu.joueur == cfg.joueur
  a_la_machine: (cfg) -> cfg.machine and jeu.joueur == (3 - cfg.joueur)

  position_ia: -> (require "ai_othello").depuis_plateau jeu.plateau, jeu.joueur
  appliquer_coup_machine: (coup, position) ->
    if coup and coup ~= 0
      x, y = position\vers_xy coup
      jeu\placer x, y
    else
      jeu\passer!

  machine_possible: true

  -- Crochets d'analyse (tâche 20, lot 3) : un coup du moteur (index de case)
  -- rendu dans le format BRUT du journal, c'est-à-dire le NOM de la case
  -- jouée (notation standard, rangée 1 en haut — cf. docs/formats.md).
  -- Un PASSAGE (coup 0) ne s'écrit pas dans le journal : nil.
  coup_vers_brut: (coup, position) ->
    x, y = position\vers_xy coup
    return nil unless x
    Notation.nom x, y, 8, 8, true

  -- Échelle logistique K de l'analyse (wp = 1/(1 + exp(-score/K))) :
  -- CALIBRÉE par mesure — 3 parties machine contre machine (bg_search
  -- niveau 2, évaluation à profondeur 4, graines 20261013/14/15), 90
  -- positions ; médiane de |score| du meilleur coup = 31,0. K est cette
  -- médiane, arrondie, de sorte que la position médiane vaille wp ≈ 0,73
  -- (le seuil « position nettement favorable » de bg_analyse).
  echelle_analyse: 31
}

Plateau = BasePlateau.etendre def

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

-- Export Plateau class for Board Games plugin, plus le `def` lui-meme (tests :
-- dessin des coups possibles, joueur au trait).
{
  :Plateau
  :def
}