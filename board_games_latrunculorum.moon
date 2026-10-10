-- board_games_latrunculorum.moon
-- Latrunculorum (Ludus Latrunculorum), adopte de la base factorisee
-- `bg_plateau` (voir l'API du `def` en tete de bg_plateau.moon).
--
-- Ce module ne contient plus QUE ce qui est propre au jeu :
--   * `Logique` : logique PURE de l'interaction (tap -> coup, selection,
--     enchainement de sauts, capture forcee, texte d'etat) branchee sur le
--     moteur `ai_latrunculorum` (SOURCE DE VERITE) ; testee sous LuaJIT ;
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
-- niveau) -- pour que les anciennes parties restent lisibles.

Blitbuffer = require"ffi/blitbuffer"
DataStorage = require"datastorage"
_ = require"gettext"
import floor, max from math
import open from io
Latrunculorum = require"ai_latrunculorum"
BasePlateau = require("bg_plateau").BasePlateau
joueurs = {'blancs', 'noirs'}

FICHIER_JEU = "latrunculorum_machine.sav"
FICHIER_CONFIG = "latrunculorum_config.sav"
CHEMIN_JEU = "#{DataStorage\getDataDir!}/#{FICHIER_JEU}"

-- Trace de journal (niveau warn pour apparaitre dans le journal de
-- l'emulateur) : sert aux parcours de fumee a prouver chaque action. La base
-- trace deja ouverture/tap/coup/annuler/nouvelle partie/bouton.
trace = (msg, ...) ->
  ok, logger = pcall require, "logger"
  if ok and logger and logger.warn
    logger.warn "TRACE boardgames : latrunculorum : #{msg}", ...
  true

-- ---------------------------------------------------------------------------
-- Logique pure (aucune dependance KOReader) : interaction tap->coup,
-- selection, enchainement de sauts, texte d'etat. Testee sous LuaJIT.
-- L'etat d'interaction `etat` = {jeu, depart (case d'origine), chemin (liste de
-- cases d'arrivee successives, vide au depart)}. `jeu` n'est modifie que par
-- `jouer` (les coups legaux viennent de jeu\coups!, moteur source de verite).
-- ---------------------------------------------------------------------------
Logique = with {}
  .idx = (x, y) -> (y - 1) * 8 + x

  .nouvelle = (opts={}) ->
    {jeu: Latrunculorum.nouveau(opts), depart: nil, chemin: {}}

  -- Coups de tour partant de la case d'origine selectionnee.
  .coups_depart = (etat) ->
    d = etat.depart
    return {} unless d
    [c for c in *etat.jeu\coups! when c.type == "tour" and c.depart[1] == d[1] and c.depart[2] == d[2]]

  -- c.chemin commence-t-il par le prefixe donne (vide => vrai) ?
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

  -- Cases atteignables au prochain pas depuis la selection courante.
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

  -- Le coup complet qui correspond exactement a depart + `chemin`, ou nil.
  .coup_pour = (etat, chemin) ->
    return nil if #chemin == 0
    for c in *Logique.coups_depart etat
      return c if egal c.chemin, chemin
    nil

  -- Y a-t-il un coup continuant `chemin` (enchainement plus long possible) ?
  .suite = (etat, chemin) ->
    for c in *Logique.coups_depart etat
      return true if #c.chemin > #chemin and prefixe c, chemin
    false

  .coup_chemin = (etat) -> Logique.coup_pour etat, etat.chemin

  -- Jouer le coup de la selection courante (terminer un enchainement).
  .terminer = (etat) ->
    coup = Logique.coup_chemin etat
    if coup
      etat.jeu\jouer coup
      etat.depart, etat.chemin = nil, {}
      return {message: nil, joue: true}
    {message: nil, joue: false}

  .selectionner = (etat, x, y) ->
    etat.depart = {x, y}
    etat.chemin = {}
    true

  -- Position courante de la piece selectionnee (arrivee du dernier pas, sinon
  -- case d'origine) ; nil sans selection.
  .position_courante = (etat) ->
    return nil unless etat.depart
    etat.chemin[#etat.chemin] or etat.depart

  -- Tap sur une case (bx, by). Modifie etat (et joue via le moteur le coup
  -- complet quand l'enchainement est decide). Renvoie {message, joue}.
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
    -- Phase 2 : selection de la piece d'origine.
    unless etat.depart
      if jeu.b[Logique.idx(bx, by)] == jeu.trait
        Logique.selectionner etat, bx, by
        return {message: nil, joue: false}
      if jeu.b[Logique.idx(bx, by)] ~= 0
        return {message: _("Ce n'est pas votre pièce."), joue: false}
      return {message: _("Sélectionnez une de vos pièces."), joue: false}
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
        etat.chemin = nouveau
        msg = Logique.suite(etat, nouveau) and _("Enchaînez ou terminez.") or nil
        return {message: msg, joue: false}
    if bx == etat.depart[1] and by == etat.depart[2]
      etat.depart, etat.chemin = nil, {}
      return {message: nil, joue: false}
    cur = etat.chemin[#etat.chemin]
    if cur and cur[1] == bx and cur[2] == by
      coup = Logique.coup_chemin etat
      if coup
        jeu\jouer coup
        etat.depart, etat.chemin = nil, {}
        return {message: nil, joue: true}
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

  -- Conversions ecran <-> moteur ; en vue retournee on inverse les LIGNES,
  -- meme convention que bg_plateau.vers_case (l'orientation est geree par la
  -- base pour les taps ; ces fonctions servent au DESSIN).
  .vers_jeu = (cx, cy, retourne) ->
    return {cx, 9 - cy} if retourne
    {cx, cy}

  .vers_ecran = (x, y, retourne) ->
    return {x, 9 - y} if retourne
    {x, y}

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
etat = {jeu: jeu, depart: nil, chemin: {}}
message_actuel = nil

def = {
  nom: "latrunculorum"
  titre: "Latrunculorum"
  colonnes: 8
  lignes: 8
  fichier_partie: FICHIER_JEU
  fichier_config: FICHIER_CONFIG
  machine_possible: true

  -- Vue noire quand l'humain joue les noirs contre la machine.
  orientation: (cfg) -> cfg.machine and cfg.joueur == 2

  nouvelle_partie_humaine: ->
    etat = Logique.nouvelle!
    jeu = etat.jeu
    message_actuel = nil
    trace "nouvelle partie"
    true

  -- Lit la sauvegarde (export texte du moteur) ; laisse l'etat initial si
  -- absente ou illisible.
  charger_sauvegarde: ->
    ok, j = pcall ->
      f = open CHEMIN_JEU, "r"
      return nil unless f
      txt = f\read "*a"
      f\close!
      Latrunculorum.importer txt
    if ok and j
      jeu = j
      etat = {jeu: jeu, depart: nil, chemin: {}}
      message_actuel = nil
      trace "sauvegarde chargée"
    true

  sauver_sauvegarde: ->
    f = open CHEMIN_JEU, "w"
    if f
      f\write jeu\exporter!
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

  -- Instantane complet (export du moteur), pour l'annulation.
  exporter: -> jeu\exporter!
  importer: (s) ->
    ok, j = pcall Latrunculorum.importer, s
    if ok and j
      jeu = j
      etat = {jeu: jeu, depart: nil, chemin: {}}
      message_actuel = nil
      true
    else
      false

  est_finie: -> jeu\vainqueur! != nil
  coups_joues: -> #jeu.pile

  -- ------------------------------------------------------------------
  -- Dessin (plateau, pieces, marques, surbrillance de selection).
  -- ------------------------------------------------------------------
  dessiner: (bb, u, ctx) ->
    nuit = ctx.nuit
    retourne = ctx.orientation
    -- En mode nuit l'affichage inverse noir et blanc : on dessine le "clair"
    -- en noir litteral pour qu'il reste clair a l'ecran (comme l'othello).
    clair = nuit and Blitbuffer.COLOR_BLACK or Blitbuffer.COLOR_WHITE
    sombre = nuit and Blitbuffer.COLOR_WHITE or Blitbuffer.COLOR_BLACK
    g = Blitbuffer.COLOR_GRAY
    lg = Blitbuffer.COLOR_DARK_GRAY
    bb\fill clair
    -- Damier.
    for sy = 1, 8
      for sx = 1, 8
        {ex, ey} = Logique.vers_jeu sx, sy, retourne
        couleur = (ex + ey) % 2 == 0 and g or lg
        bb\paintRect floor((sx - 1) * u), floor((sy - 1) * u), floor(u), floor(u), couleur
    -- Grille.
    for i = 0, 8
      bb\paintRect 0, floor(i * u), floor(8 * u), 1, sombre
      bb\paintRect floor(i * u), 0, 1, floor(8 * u), sombre
    -- Pieces (codes moteur : 1/2 actives, 3/4 marquees a retirer).
    for x = 1, 8
      for y = 1, 8
        v = jeu.b[Logique.idx(x, y)]
        continue if v == 0
        {sx, sy} = Logique.vers_ecran x, y, retourne
        cx = floor((sx - 0.5) * u)
        cy = floor((sy - 0.5) * u)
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
    -- Surbrillance : position courante selectionnee, destinations.
    if etat.depart
      cur = Logique.position_courante etat
      {sx, sy} = Logique.vers_ecran cur[1], cur[2], retourne
      bb\paintRect floor((sx - 1) * u + 2), floor((sy - 1) * u + 2), floor(u - 4), floor(u - 4), Blitbuffer.COLOR_GREEN
      for d in *Logique.destinations etat
        {dx, dy} = Logique.vers_ecran d[1], d[2], retourne
        bb\paintRect floor((dx - 1) * u + u / 4), floor((dy - 1) * u + u / 4), floor(u / 2), floor(u / 2), Blitbuffer.COLOR_GREEN
    true

  -- Interaction humaine : vrai si l'etat du moteur a change (coup joue).
  tap: (x, y) ->
    trace "tap", x, y
    res = Logique.tap etat, x, y
    message_actuel = res.message
    trace "coup joué" if res.joue
    res.joue

  texte_statut: ->
    lignes = {}
    for ligne in (Logique.etat_texte etat)\gmatch "[^\n]+"
      lignes[#lignes + 1] = ligne
    lignes[#lignes + 1] = message_actuel if message_actuel
    lignes

  cote_humain: (cfg) -> jeu.trait == cfg.joueur
  a_la_machine: (cfg) -> cfg.machine and jeu.trait == (3 - cfg.joueur)

  position_ia: -> jeu
  appliquer_coup_machine: (coup, position) ->
    if coup
      jeu\jouer coup
      message_actuel = nil
      trace "coup machine joué"
    else
      message_actuel = _("La machine n'a pas trouvé de coup.")
      trace "machine sans coup"
    true

  -- Extra de la barre : « Terminer » clôt un enchainement de sauts. La base
  -- l'encadre (historique, sauvegarde, tour machine) via jouer_humain.
  boutons_extra: {
    {icone: "check", nom: "Terminer", actif: false}
  }
  action_extra: (nom, base) ->
    if nom == "Terminer"
      trace "terminer"
      base\jouer_humain ->
        res = Logique.terminer etat
        message_actuel = res.message
        res.joue
    true
  extra_actif: (nom) ->
    nom == "Terminer" and etat.depart != nil and #etat.chemin > 0
}

Plateau = BasePlateau.etendre def

-- Export Plateau + Logique + donnees pures (pour tests purs) du plugin.
{
  :Plateau
  :Logique
  :couleur_pion
  :def
}
