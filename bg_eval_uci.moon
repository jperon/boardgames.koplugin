-- bg_eval_uci.moon
-- Evaluateur Stockfish des positions d'echecs, pour l'analyse de parties
-- (Lot 3). Meme contrat que bg_eval_search (tache 20), defini dans
-- bg_analyse.moon :
--
--   ev = EvalUci.nouveau {chemin, uimanager, profondeur|temps}
--   ev\evaluer demande, rappel   -- NON bloquant ; rappel(resultat) une fois
--   ev\annuler!                  -- abandonne l'evaluation en cours, sans rappel
--   ev\fermer!                   -- libere le moteur, idempotent
--
--   demande = {coups_uci = liste, fen = nil|"..."}   (coups depuis la position
--             de depart, comme le journal des echecs)
--   resultat = {
--     meilleur  = coup UCI du journal, ou nil si la position est terminale
--     wp        = probabilite de gain du JOUEUR AU TRAIT, dans [0,1]
--     second_wp = wp du deuxieme meilleur coup, nil s'il n'y en a pas
--     terminale = vrai si la position est terminee (mat ou pat)
--   }
--
-- MultiPV 2 : le second wp vient de la deuxieme variante rendue par le moteur.
-- Score `mate N` : N > 0 -> wp 1, N < 0 -> wp 0 (le mat n'est pas « terminal »
-- tant que le joueur au trait peut jouer). Position terminee : mat -> wp 0,
-- pat -> wp 0,5, et aucun coup.
--
-- Le sondage avance dans la boucle UIManager comme `adversaire_uci` : `evaluer`
-- ecrit `position` + `go depth d`, puis replanifie un sondage par
-- `UIManager:scheduleIn`. `uimanager` est injectable (test/faux_uimanager.moon)
-- et l'ensemble reste testable hors KOReader avec un transport factice.

Uci = require "bg_uci"
Analyse = require "bg_analyse"

defaut_uimanager = ->
  ok, u = pcall require, "ui/uimanager"
  ok and u or nil

EvalUci = {}

-- Profondeur par defaut (`go depth`) : 16 — Stockfish 11 sous-estime la
-- position de la partie de l'Opéra à 12 (cp -161 vs -1353 à 16).
PROFONDEUR_DEFAUT = 16

EvalUci.nouveau = (opts={}) ->
  e = {
    chemin: opts.chemin or Uci.localiser_binaire!
    uimanager: opts.uimanager or defaut_uimanager!
    -- `profondeur` (coups de recherche) ou, a defaut, `temps` (ms de calcul).
    profondeur: opts.profondeur or PROFONDEUR_DEFAUT
    temps: opts.temps
    -- Nombre de variantes demandees (2 : le deuxieme wp sert a « grand coup »).
    multipv: opts.multipv or 2
    intervalle: opts.intervalle or 0.05
    max_sondages: opts.max_sondages or 400
    -- Un fils UCI tue en pleine analyse est relance une fois ; la position est
    -- rejouee sur le nouveau moteur (memes regles que pour l'adversaire).
    relances: if opts.relances == nil then 1 else opts.relances
    relances_faites: 0
    demande_ref: nil
    uci: opts.uci
    transport: opts.transport
    prete: false
    annule: false
    tache: nil
    rappel: nil
    sondages: 0
  }
  setmetatable e, __index: EvalUci.methodes
  e

-- wp d'une info `{cp = n}` ou `{mat = n}` du client UCI ; nil si absente.
-- Convention : mat > 0 = le joueur au trait mate (wp 1), mat < 0 = il est
-- mate (wp 0), mat 0 = mat NOW (traite comme terminal, jamais renvoye ici).
EvalUci.wp = (info) ->
  return nil unless type(info) == "table"
  if info.mat
    return (info.mat > 0) and 1 or 0
  if info.cp
    return Analyse.wp_depuis_cp info.cp
  nil

EvalUci.methodes = {
  -- Demarre le processus Stockfish et fait la poignee de main UCI. Renvoie
  -- true, ou nil + message. Idempotent.
  demarrer: =>
    return true if @prete
    if @uci
      @prete = true
      return true
    transport = @transport
    unless transport
      return nil, "aucun binaire Stockfish trouvé" unless @chemin
      transport, err = Uci.transport_processus @chemin
      return nil, err unless transport
    @transport = transport
    @uci = Uci.nouveau transport
    ok, err = @uci\demarrer!
    unless ok
      @uci\arreter!
      @uci, @transport = nil, nil
      return nil, err
    @prete = true
    true

  disponible: => @prete and @uci != nil

  -- Non bloquant : prepare la position, lance `go depth d` (ou `go movetime`)
  -- et planifie les sondages. `rappel(resultat)` est appele UNE fois dans la
  -- boucle UIManager ; `resultat` vaut nil si le moteur n'a pas repondu a
  -- temps. Renvoie false + message si le moteur n'a pas demarre.
  evaluer: (demande, rappel) =>
    unless @demarrer!
      return nil, "moteur non démarré"
    @annuler!
    @annule = false
    @rappel = rappel
    @sondages = 0
    @relances_faites = 0
    @demande_ref = demande
    @lancer_evaluation!
    true

  -- Envoie la position et relance `go` sur le moteur courant. Republie apres
  -- une relocation : le nouveau processus n'a ni MultiPV ni la position.
  lancer_evaluation: =>
    demande = @demande_ref
    coups = (demande and demande.coups_uci) or {}
    -- La session d'analyse et le Fond transmettent la position dans
    -- `demande.position` (le `def.position_ia` du jeu) : elle porte la FEN de
    -- départ et le mode Chess960 aux échecs.
    position = demande and demande.position
    fen = demande and demande.fen
    if fen == nil and type(position) == "table" then
      fen = position.fen
    chess960 = demande and demande.chess960
    if chess960 == nil and type(position) == "table"
      chess960 = position.chess960
    @uci\chess960 chess960 and true or false
    @uci\multipv @multipv
    @uci\position coups, fen
    if @temps
      -- Recherche par duree : `go movetime` (meme mecanisme que l'adversaire).
      @uci.movetime = @temps
      @uci\chercher_profondeur!
    else
      @uci\chercher_profondeur @profondeur
    @planifier!
    true

  -- L'enfant est mort : on le reap sans `quit`, on ouvre un nouveau moteur et
  -- on rejoue la position. Au plus `relances` fois.
  redemarrer: =>
    if @transport and @transport.fermer
      @transport\fermer!
    @uci, @transport, @prete = nil, nil, false
    ok, err = @demarrer!
    unless ok
      @rendre nil
      return false
    @sondages = 0
    @lancer_evaluation!
    true

  -- Abandonne l'evaluation en cours, SANS rappel. Idempotent.
  annuler: =>
    @annule = true
    if @tache and @uimanager
      @uimanager\unschedule @tache
    @tache = nil
    @rappel = nil
    nil

  -- Libere le processus moteur (quit, puis attente ; aucun orphelin) et
  -- deplanifie. Idempotent.
  fermer: =>
    @annuler!
    if @uci
      @uci\arreter!
      @uci = nil
    @transport = nil
    @prete = false
    nil

  planifier: =>
    @tache = -> @sonder!
    if @uimanager
      @uimanager\scheduleIn @intervalle, @tache
    else
      @tache!
    true

  -- Un sondage : la recherche est finie quand le `bestmove` est consomme, y
  -- compris `(none)` (position terminale) ; sinon on replanifie ou on abandonne
  -- apres `max_sondages`.
  sonder: =>
    return if @annule or not @uci
    @tache = nil
    coup = @uci\sonder!
    if coup != nil or @uci\fin!
      @rendre @resultat coup
      return true
    if @relances_faites < @relances and @transport and @transport.mort and @transport\mort!
      @relances_faites += 1
      return true if @redemarrer!
    @sondages += 1
    if @sondages >= @max_sondages
      @rendre nil
      return true
    @planifier!
    true

  -- Construit le resultat du contrat commun a partir des `info` du client UCI.
  resultat: (coup) =>
    fin = @uci\fin!
    if fin == "mate"
      return {meilleur: nil, wp: 0, second_wp: nil, terminale: true}
    if fin == "pat"
      return {meilleur: nil, wp: 0.5, second_wp: nil, terminale: true}
    infos = @uci\infos!
    premiere = infos[1]
    return nil unless premiere
    {
      meilleur: (premiere.pv and premiere.pv[1]) or coup
      wp: EvalUci.wp premiere
      second_wp: EvalUci.wp infos[2]
      terminale: false
    }

  -- Appelle le rappel une fois et journalise ; rien apres annulation.
  rendre: (resultat) =>
    r, @rappel = @rappel, nil
    return unless r
    ok, logger = pcall require, "logger"
    if ok and logger and logger.dbg
      if resultat
        logger.dbg "analyse : wp #{tostring resultat.wp}, meilleur #{tostring resultat.meilleur}"
      else
        logger.dbg "analyse : le moteur n'a pas répondu"
    r resultat
}

EvalUci