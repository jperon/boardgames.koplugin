-- board_games_latrunculorum.moon
-- Latrunculorum (Ludus Latrunculorum), adopte de la base factorisee
-- `bg_plateau` (voir l'API du `def` en tete de bg_plateau.moon).
--
-- Ce module ne contient plus QUE ce qui est propre au jeu :
--   * `Logique` : logique PURE de l'interaction (tap -> coup, selection,
--     retrait, journal des coups, texte d'etat) branchee sur le moteur
--     `ai_latrunculorum` (SOURCE DE VERITE) ; testee sous LuaJIT ;
--   * la table `couleur_pion` (joueur -> couleurs du disque), pure et testee,
--     pour que la pose d'un pion BLANC s'affiche bien comme un disque blanc a
--     contour noir (et inversement en mode nuit) ;
--   * le `def` fourni a `bg_plateau`.
-- Tout le cycle de vie commun (ouverture, disposition, barre d'icones, tour de
-- machine, annulation, reglages, sauvegarde/reprise, fermeture) est fourni par
-- la base.
--
-- Sauvegardes : on garde les NOMS et FORMATS d'avant la base --
-- <datadir>/latrunculorum_machine.sav (export texte du moteur) et
-- <datadir>/latrunculorum_config.sav (config multi-lignes machine/joueur/
-- niveau). Le journal des coups est appendu a l'export sous la forme
-- `\njournal=<codage>:<camp>|<codage>:<camp>…` : il fait partie de l'etat
-- (l'annulation le restaure comme le reste).
--
-- Orientation : le latrunculorum n'est JAMAIS retourne (le def n'a pas
-- `orientation`, et `Logique` n'a plus de conversion ecran <-> moteur) : la
-- notation des cases ne depend donc jamais de l'affichage.

Blitbuffer = require"ffi/blitbuffer"
DataStorage = require"datastorage"
_ = require"gettext"
import abs, floor, max from math
import open from io
Latrunculorum = require"ai_latrunculorum"
Notation = require"bg_notation"
BasePlateau = require("bg_plateau").BasePlateau
ui_common = require"ui_common"
joueurs = {'blancs', 'noirs'}

FICHIER_JEU = "latrunculorum_machine.sav"
FICHIER_CONFIG = "latrunculorum_config.sav"
CHEMIN_JEU = "#{DataStorage\getDataDir!}/#{FICHIER_JEU}"

-- Trace de journal (fabrique commune `ui_common.traceur`, prefixe fixe) ;
-- niveau warn pour apparaitre dans le journal de l'emulateur : sert aux
-- parcours de fumee a prouver chaque action. La base trace deja
-- ouverture/tap/coup/annuler/nouvelle partie/bouton.
trace = ui_common.traceur "latrunculorum"

-- ---------------------------------------------------------------------------
-- Logique pure (aucune dependance KOReader) : interaction tap->coup,
-- selection, retrait, texte d'etat. Testee sous LuaJIT.
-- L'etat d'interaction `etat` = {jeu, depart (case d'origine), chemin (toujours
-- vide : plus d'enchainement de sauts, un coup = un pas simple OU un saut
-- simple), journal (codages des coups joues), camps (camp ayant joue chaque
-- coup)}. `jeu` n'est modifie que par `jouer` (les coups legaux viennent de
-- jeu\coups!, moteur source de verite).
-- ---------------------------------------------------------------------------
-- Efface la selection courante (pas d'enchainement : un coup = un pas simple
-- OU un saut simple). hors du bloc `with` pour rester une simple locale.
deselectionner = (etat) ->
  etat.depart, etat.chemin = nil, {}
  true

Logique = with {}
  .idx = (x, y) -> (y - 1) * 8 + x

  .nouvelle = (opts={}) ->
    {jeu: Latrunculorum.nouveau(opts), depart: nil, chemin: {}, journal: {}, camps: {}}

  -- Nom d'une case moteur : notation des blancs (le plateau n'est jamais
  -- retourne, la notation ne depend donc pas de l'affichage).
  .nom = (x, y) -> Notation.nom x, y, 8, false

  -- Codage d'un coup du moteur, injectif sur les coups legaux d'une position :
  --   pose     « d4 »
  --   tour     « a2a3 » (depart + arrivee ; le saut se deduit de la geometrie)
  --   retrait  « xd4 »
  .codage = (c) ->
    if c.type == "placement"
      return Notation.nom c.x, c.y, 8, false
    if c.type == "retrait"
      return "x#{Notation.nom c.x, c.y, 8, false}"
    a = c.chemin[#c.chemin]
    "#{Notation.nom c.depart[1], c.depart[2], 8, false}#{Notation.nom a[1], a[2], 8, false}"

  -- Joue un coup du moteur en journalisant son codage et le camp qui l'a joue
  -- (le trait AVANT le coup). TOUTE execution de coup passe ici : taps humains
  -- et coup machine.
  .jouer = (etat, coup) ->
    etat.journal or= {}
    etat.camps or= {}
    etat.journal[#etat.journal + 1] = Logique.codage coup
    etat.camps[#etat.camps + 1] = etat.jeu.trait
    etat.jeu\jouer coup
    true

  -- Coups de tour partant de la case d'origine selectionnee.
  .coups_depart = (etat) ->
    d = etat.depart
    return {} unless d
    [c for c in *etat.jeu\coups! when c.type == "tour" and c.depart[1] == d[1] and c.depart[2] == d[2]]

  -- Coups « retrait » proposes par le moteur (§4bis : au moins deux pieces
  -- marquees valides et aucune encore retiree ce tour). Le joueur doit d'abord
  -- en choisir une.
  -- Les coups « retrait » sont exactement le cas ou `coups!` s'arrete apres
  -- `marques_valides!` (phase 2, >= 2 marques mures, pas de retrait deja fait).
  -- Les calculer directement evite de generer TOUS les coups de jeu (des
  -- dizaines de tables) a chaque rafraichissement : `tap`, `etat_texte` et
  -- `dessiner` appellent tous les trois `retraits`. Pas de cache : les ages et
  -- le plateau peuvent aussi etre modifies directement (tests, import), et un
  -- cache deviendrait alors perime.
  .retraits = (etat) ->
    jeu = etat.jeu
    return {} if jeu.phase ~= 2 or jeu.retire
    pieces = jeu\pieces_a_retirer!
    return {} if #pieces < 2
    [{type: "retrait", x: p[1], y: p[2]} for p in *pieces]

  -- Cases d'arrivee des coups de tour de la selection (le chemin d'un coup ne
  -- contient qu'UNE case). Utilise par le dessin.
  .destinations = (etat) ->
    res, vu = {}, {}
    for c in *Logique.coups_depart etat
      s = c.chemin[1]
      continue unless s
      k = s[1] * 100 + s[2]
      unless vu[k]
        vu[k] = true
        res[#res + 1] = {s[1], s[2]}
    res

  -- Le coup « tour » de la selection vers (bx, by), ou nil.
  .coup_pour = (etat, bx, by) ->
    for c in *Logique.coups_depart etat
      s = c.chemin[1]
      return c if s and s[1] == bx and s[2] == by
    nil

  .selectionner = (etat, x, y) ->
    etat.depart = {x, y}
    etat.chemin = {}
    true

  -- Position de la piece selectionnee = case d'origine (pas d'enchainement).
  .position_courante = (etat) ->
    etat.depart

  -- Tap sur une case (bx, by). Modifie etat (et joue via le moteur le coup
  -- complet quand le coup est decide). Renvoie {message, joue}.
  .tap = (etat, bx, by) ->
    jeu = etat.jeu
    if jeu\fin! != nil
      return {message: Logique.etat_texte etat, joue: false}
    if jeu.phase == 1
      for c in *jeu\coups!
        if c.x == bx and c.y == by
          Logique.jouer etat, c
          return {message: nil, joue: true}
      return {message: _("Case occupée ou hors limite."), joue: false}
    -- Phase 2.
    v = jeu.b[Logique.idx(bx, by)]
    -- §4bis : un retrait est demande -> SEUL le tap sur une piece eligible est
    -- accepte ; le trait ne change pas, le joueur jouera ensuite son coup.
    retraits = Logique.retraits etat
    if #retraits > 0
      for c in *retraits
        if c.x == bx and c.y == by
          Logique.jouer etat, c
          deselectionner etat
          return {message: nil, joue: true}
      return {message: _("Choisissez la pièce à retirer."), joue: false}
    -- Pas de selection : on choisit la piece d'origine.
    unless etat.depart
      if v == jeu.trait
        Logique.selectionner etat, bx, by
        return {message: nil, joue: false}
      if v == jeu.trait + 2
        return {message: _("Cette pièce est capturée : elle ne peut plus bouger."), joue: false}
      if v ~= 0
        return {message: _("Ce n'est pas votre pièce."), joue: false}
      return {message: _("Sélectionnez une de vos pièces."), joue: false}
    -- Selection en cours : destination, deselection, ou autre piece a soi.
    coup = Logique.coup_pour etat, bx, by
    if coup
      Logique.jouer etat, coup
      deselectionner etat
      return {message: nil, joue: true}
    if bx == etat.depart[1] and by == etat.depart[2]
      deselectionner etat
      return {message: nil, joue: false}
    if v == jeu.trait
      Logique.selectionner etat, bx, by
      return {message: nil, joue: false}
    if v == jeu.trait + 2
      return {message: _("Cette pièce est capturée : elle ne peut plus bouger."), joue: false}
    if v ~= 0
      return {message: _("Une pièce ne peut aller que sur une case libre voisine."), joue: false}
    d = etat.depart
    pas = abs(bx - d[1]) + abs(by - d[2])
    if pas == 2
      return {message: _("On ne saute que par-dessus UNE de ses propres pièces, vers une case libre."), joue: false}
    {message: _("Destination invalide."), joue: false}

  -- §6 : le compteur affiche le décompte du résultat : une pièce marquée
  -- (code c+2) encore sur le plateau compte pour son camp, comme une active.
  compte = (jeu, c) ->
    n = 0
    for i = 1, 64
      n += 1 if jeu.b[i] == c or jeu.b[i] == c + 2
    n

  .fin_texte = (vainqueur) ->
    if vainqueur == "nul"
      return _("Match nul.")
    if vainqueur == 1
      return _("Les blancs gagnent.")
    _("Les noirs gagnent.")

  -- Texte d'etat (une chaine, pour les tests) affiche dans le panneau.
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
    -- §4 : le retrait automatique d'une marque unique a déjà été fait par le
    -- moteur à la fin du coup adverse. Le message n'a donc de sens que si un
    -- TAP peut effectivement retirer (au moins deux marques mûres) : sinon le
    -- joueur verrait « Retirez » alors que toucher la pièce répondrait
    -- « cette pièce est capturée : elle ne peut plus bouger ».
    if #(Logique.retraits etat) > 0
      txt ..= "Choisissez la pièce à retirer.\n"
      txt ..= "Retirez vos pièces capturées.\n"
    if etat.depart
      cur = Logique.position_courante etat
      txt ..= "Pièce #{cur[1]},#{cur[2]} sélectionnée.\n"
    txt

-- ---------------------------------------------------------------------------
-- Couleurs des pions (PUR, testable) : joueur 1 = blancs (disque clair a
-- contour sombre), joueur 2 = noirs (disque sombre a contour clair). En mode
-- nuit, l'affichage inverse noir et blanc : on echange les deux pour que la
-- piece blanche reste blanche a l'ecran. Le bug corrige : auparavant le
-- contour etait dessine en remplissant le disque interieur (paintCircle sans
-- epaisseur d'anneau), si bien qu'un pion blanc apparaissait noir.
couleur_pion = (joueur, nuit) ->
  clair = nuit and "noir" or "blanc"
  sombre = nuit and "blanc" or "noir"
  if joueur == 2
    {remplissage: sombre, contour: clair}
  else
    {remplissage: clair, contour: sombre}

-- Traduit une couleur symbolique ("blanc"/"noir") en couleur litterale du
-- tampon en tenant compte de l'inversion d'affichage du mode nuit.
couleur_litterale = (nom, nuit) ->
  if nom == "blanc"
    nuit and Blitbuffer.COLOR_BLACK or Blitbuffer.COLOR_WHITE
  else
    nuit and Blitbuffer.COLOR_WHITE or Blitbuffer.COLOR_BLACK

-- ---------------------------------------------------------------------------
-- Etat partage du jeu (le `def` n'a pas de self : ses fonctions sont appelees
-- en fonction simple par la base).
-- ---------------------------------------------------------------------------
jeu = Latrunculorum.nouveau!
etat = {jeu: jeu, depart: nil, chemin: {}, journal: {}, camps: {}}
message_actuel = nil

-- Instantane complet du `def` : export du moteur + ligne `journal=` (une
-- entree « <codage>:<camp> » par coup).
journal_ligne = (etat) ->
  ["#{etat.journal[i]}:#{etat.camps[i]}" for i = 1, #etat.journal]

-- Coupe un instantane : texte moteur, codages, camps. nil si la ligne
-- `journal=` est absente (instantane incomplet).
separer_instantane = (s) ->
  tete, ligne = (s or "")\match "^(.*)\njournal=([^\n]*)$"
  return nil unless tete
  codes, camps = {}, {}
  for e in *Notation.separer ligne
    code, camp = e\match "^([^:]+):(%d+)$"
    if code
      codes[#codes + 1] = code
      camps[#camps + 1] = tonumber camp
  tete, codes, camps

-- Restaure l'etat partage depuis un instantane coupe en deux.
restaurer = (tete, codes, camps) ->
  ok, j = pcall Latrunculorum.importer, tete
  if ok and j
    jeu = j
    etat = {jeu: j, depart: nil, chemin: {}, journal: codes, camps: camps}
    message_actuel = nil
    true
  else
    false

-- Instantane complet (export du moteur + journal), pour l'annulation.
exporter = ->
  "#{jeu\exporter!}\njournal=#{Notation.joindre journal_ligne etat}"

importer = (s) ->
  tete, codes, camps = separer_instantane s
  return false unless tete
  restaurer tete, codes, camps

def = {
  nom: "latrunculorum"
  titre: "Latrunculorum"
  colonnes: 8
  lignes: 8
  fichier_partie: FICHIER_JEU
  fichier_config: FICHIER_CONFIG
  machine_possible: true

  -- Pas d'orientation : le plateau du latrunculorum n'est jamais retourne.

  nouvelle_partie_humaine: ->
    etat = Logique.nouvelle!
    jeu = etat.jeu
    message_actuel = nil
    trace "nouvelle partie"
    true

  -- Journal des coups bruts joues depuis le debut de la partie (voir
  -- `rejouer!`) ; le def ne renvoie pas sa propre table.
  coups: -> [c for c in *etat.journal]

  -- Rejoue une liste de codages depuis une partie neuve ; faux au premier coup
  -- introuvable parmi les coups legaux.
  rejouer: (liste) ->
    etat = Logique.nouvelle!
    jeu = etat.jeu
    message_actuel = nil
    for code in *liste
      coup = nil
      for c in *jeu\coups!
        if Logique.codage(c) == code
          coup = c
          break
      return false unless coup
      Logique.jouer etat, coup
    true

  -- « Dernier coup : blancs d4 »
  noter_dernier: ->
    return nil if #etat.journal == 0
    Notation.ligne_dernier_coup "#{joueurs[etat.camps[#etat.journal]]} #{etat.journal[#etat.journal]}"

  -- Lit la sauvegarde (export du moteur + journal) ; laisse l'etat initial si
  -- absente ou illisible.
  charger_sauvegarde: ->
    ok, s = pcall ->
      f = open CHEMIN_JEU, "r"
      return nil unless f
      txt = f\read "*a"
      f\close!
      txt
    if ok and s
      tete, codes, camps = separer_instantane s
      if tete and restaurer tete, codes, camps
        trace "sauvegarde chargée"
    true

  sauver_sauvegarde: ->
    f = open CHEMIN_JEU, "w"
    if f
      f\write exporter!
      f\close!
    true

  -- Garde l'ancien format multi-lignes de latrunculorum_config.sav
  -- (machine/joueur/niveau) ; charger_config le relit.
  ecrire_config: (chemin, config) ->
    f = open chemin, "w"
    if f
      f\write "machine #{config.machine and 1 or 0}\n"
      f\write "joueur #{config.joueur or 1}\n"
      f\write "niveau #{config.niveau or 5}\n"
      f\close!
    true

  -- Instantane complet (export du moteur + journal), pour l'annulation.
  exporter: exporter
  importer: importer

  est_finie: -> jeu\vainqueur! != nil
  resultat_partie: ->
    v = jeu\vainqueur!
    return nil unless v
    if v == "nul"
      "1/2-1/2"
    elseif v == 1
      "1-0"
    else
      "0-1"
  coups_joues: -> #jeu.pile

  -- ------------------------------------------------------------------
  -- Dessin (plateau, pieces, marques, surbrillance de selection et retraits ;
  -- les DESTINATIONS ne sont montrees que si l'option commune ctx.aide).
  -- ------------------------------------------------------------------
  dessiner: (bb, u, ctx) ->
    nuit = ctx.nuit
    -- En mode nuit l'affichage inverse noir et blanc : on dessine le "clair"
    -- en noir litteral pour qu'il reste clair a l'ecran (comme l'othello).
    clair = nuit and Blitbuffer.COLOR_BLACK or Blitbuffer.COLOR_WHITE
    sombre = nuit and Blitbuffer.COLOR_WHITE or Blitbuffer.COLOR_BLACK
    g = Blitbuffer.COLOR_GRAY
    lg = Blitbuffer.COLOR_DARK_GRAY
    bb\fill clair
    -- Damier.
    for y = 1, 8
      for x = 1, 8
        couleur = (x + y) % 2 == 0 and g or lg
        bb\paintRect floor((x - 1) * u), floor((y - 1) * u), floor(u), floor(u), couleur
    -- Grille.
    for i = 0, 8
      bb\paintRect 0, floor(i * u), floor(8 * u), 1, sombre
      bb\paintRect floor(i * u), 0, 1, floor(8 * u), sombre
    -- Pieces (codes moteur : 1/2 actives, 3/4 marquees a retirer).
    for x = 1, 8
      for y = 1, 8
        v = jeu.b[Logique.idx(x, y)]
        continue if v == 0
        cx = floor((x - 0.5) * u)
        cy = floor((y - 0.5) * u)
        r = floor(0.34 * u)
        anneau = r > 3 and floor(r / 5) or 1
        marquee = v == 3 or v == 4
        base = marquee and (v - 2) or v
        if marquee
          -- Piece capturee, en attente de retrait : disque gris barre.
          bb\paintCircle cx, cy, r, Blitbuffer.COLOR_GRAY
          bb\paintCircle cx, cy, r, sombre, anneau
          bb\paintRect cx - r, cy - floor(r / 6), 2 * r, max(1, floor(r / 3)), sombre
          bb\paintRect cx - r, cy + floor(r / 6), 2 * r, max(1, floor(r / 3)), sombre
        else
          coul = couleur_pion base, nuit
          remplissage = couleur_litterale coul.remplissage, nuit
          contour = couleur_litterale coul.contour, nuit
          bb\paintCircle cx, cy, r, remplissage
          bb\paintCircle cx, cy, r, contour, anneau
    -- Surbrillance : position selectionnee, destinations.
    if etat.depart
      cur = Logique.position_courante etat
      bb\paintRect floor((cur[1] - 1) * u + 2), floor((cur[2] - 1) * u + 2), floor(u - 4), floor(u - 4), Blitbuffer.COLOR_GREEN
      -- Destinations : option commune « afficher les mouvements possibles »
      -- (ctx.aide, definie par joueur), desactivee par defaut. La
      -- surbrillance du pion selectionne reste, elle, toujours visible.
      if ctx.aide
        for d in *Logique.destinations etat
          bb\paintRect floor((d[1] - 1) * u + u / 4), floor((d[2] - 1) * u + u / 4), floor(u / 2), floor(u / 2), Blitbuffer.COLOR_GREEN
    -- Pieces retirables (§4bis) : toujours mises en evidence (le choix du
    -- retrait est obligatoire, il faut savoir quoi toucher).
    for c in *Logique.retraits etat
      bb\paintRect floor((c.x - 1) * u + u / 4), floor((c.y - 1) * u + u / 4), floor(u / 2), floor(u / 2), Blitbuffer.COLOR_GREEN
    true

  -- Interaction humaine : vrai si l'etat du moteur a change (coup joue).
  tap: (x, y) ->
    trace "tap", x, y
    res = Logique.tap etat, x, y
    message_actuel = res.message
    res.joue

  texte_statut: ->
    lignes = {}
    for ligne in (Logique.etat_texte etat)\gmatch "[^\n]+"
      lignes[#lignes + 1] = ligne
    lignes[#lignes + 1] = message_actuel if message_actuel
    lignes

  cote_humain: (cfg) -> jeu.trait == cfg.joueur
  a_la_machine: (cfg) -> cfg.machine and jeu.trait == (3 - cfg.joueur)
  -- Option « mouvements possibles » : a deux joueurs, c'est celui au trait.
  joueur_au_trait: -> jeu.trait

  position_ia: -> jeu
  -- Copie indépendante pour l'analyse en arrière-plan : reconstruction par le
  -- moteur à partir de l'EXPORT DU MOTEUR (jeu\exporter!, PAS def.exporter qui
  -- ajoute le journal). bg_search joue/annule sur cette copie, jamais sur le
  -- moteur vivant.
  position_copie: -> Latrunculorum.importer jeu\exporter!
  appliquer_coup_machine: (coup, position) ->
    -- Un coup « retrait » ne change pas le trait : la base rappelle alors la
    -- machine (tour! -> a_la_machine toujours vrai) jusqu'a son coup normal.
    if coup
      Logique.jouer etat, coup
      message_actuel = nil
      trace "coup machine joué", coup.type
    else
      message_actuel = _("La machine n'a pas trouvé de coup.")
      trace "machine sans coup"
    true

  -- Crochets d'analyse (tâche 20, lot 3) : un coup du MOTEUR rendu dans le
  -- format BRUT du journal, c'est-à-dire exactement `Logique.codage`
  -- (pose, tour, retrait — cf. docs/formats.md). C'est le seul codeur, donc
  -- le couplage ne peut pas diverger.
  coup_vers_brut: (coup) -> Logique.codage coup

  -- Échelle logistique K de l'analyse (wp = 1/(1 + exp(-score/K))) :
  -- CALIBRÉE par mesure — 3 parties machine contre machine (bg_search
  -- niveau 2, évaluation à profondeur 4, graines 20261013/14/15), 90
  -- positions ; médiane de |score| du meilleur coup = 9,0. K est cette
  -- médiane, de sorte que la position médiane vaille wp ≈ 0,73 (le seuil
  -- « position nettement favorable » de bg_analyse).
  echelle_analyse: 9
}

Plateau = BasePlateau.etendre def

-- Export Plateau + Logique + donnees pures (pour tests purs) du plugin.
{
  :Plateau
  :Logique
  :couleur_pion
  :def
}
