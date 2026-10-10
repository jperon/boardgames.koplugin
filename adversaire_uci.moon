-- Contrôleur d'adversaire Stockfish (échecs), branché sur le client uci.moon.
-- Même interface que adversaire.moon (agent U1) :
--   adv = AdversaireUci.nouveau {niveau: n, chemin: "..."}
--   adv\reflechir position, rappel   -- non bloquant, rappel(coup) une fois
--   adv\annuler!                     -- abandonne, sans rappel
--   adv\fermer!                      -- libère le moteur, idempotent
-- `position` = {coups_uci: {"e2e4", ...}, fen: nil|"..."}.
--
-- La recherche avance dans la boucle UIManager : `reflechir` envoie `go` puis
-- replanifie un sondage par `UIManager:scheduleIn`. `uimanager` est injectable
-- (test/faux_uimanager.moon) pour rester testable hors KOReader.

Uci = require "bg_uci"

defaut_uimanager = ->
  ok, u = pcall require, "ui/uimanager"
  ok and u or nil

AdversaireUci = {}

AdversaireUci.nouveau = (opts={}) ->
  a = {
    niveau: opts.niveau or 5
    chemin: opts.chemin or Uci.localiser_binaire!
    uimanager: opts.uimanager or defaut_uimanager!
    -- Intervalle entre deux sondages (s) et nombre maximal de sondages avant
    -- d'abandonner une réflexion sans réponse.
    intervalle: opts.intervalle or 0.05
    max_sondages: opts.max_sondages or 400
    uci: opts.uci
    transport: opts.transport
    prete: false
    annule: false
    tache: nil
    rappel: nil
    sondages: 0
  }
  setmetatable a, __index: AdversaireUci.methodes
  a

AdversaireUci.methodes = {
  -- Démarre le processus Stockfish et fait la poignée de main UCI, puis
  -- applique le niveau. Renvoie true, ou nil + message. Idempotent.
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
    @uci\niveau @niveau
    @prete = true
    true

  -- Renvoie vrai si le moteur est prêt à réfléchir.
  disponible: => @prete and @uci != nil

  -- Non bloquant : prépare la position, lance `go` et planifie les sondages.
  -- `rappel(coup)` est appelé une fois dans la boucle UIManager ; `coup` vaut
  -- nil si le moteur n'a pas répondu à temps.
  reflechir: (position, rappel) =>
    return nil, "moteur non démarré" unless @disponible!
    @annuler!
    @annule = false
    @rappel = rappel
    @sondages = 0
    coups = (position and position.coups_uci) or {}
    fen = position and position.fen
    @uci\position coups, fen
    @uci\chercher!
    @planifier!
    true

  -- Abandonne la réflexion en cours, sans rappel. Idempotent.
  annuler: =>
    @annule = true
    if @tache and @uimanager
      @uimanager\unschedule @tache
    @tache = nil
    @rappel = nil
    nil

  -- Libère le processus moteur (quit, puis attente ; aucun orphelin) et
  -- déplanifie. Idempotent.
  fermer: =>
    @annuler!
    if @uci
      @uci\arreter!
      @uci = nil
    @transport = nil
    @prete = false
    nil

  -- Planifie le prochain sondage.
  planifier: =>
    @tache = -> @sonder!
    if @uimanager
      @uimanager\scheduleIn @intervalle, @tache
    else
      -- Sans ordonnanceur (ex. appel direct), on sonde immédiatement.
      @tache!
    true

  -- Un sondage : rend le coup au rappel s'il est prêt, sinon replanifie ou
  -- abandonne après `max_sondages`.
  sonder: =>
    return if @annule or not @uci
    @tache = nil
    coup = @uci\sonder!
    if coup
      r, @rappel = @rappel, nil
      r coup if r
      return true
    @sondages += 1
    if @sondages >= @max_sondages
      r, @rappel = @rappel, nil
      r nil if r
      return true
    @planifier!
    true
}

AdversaireUci
