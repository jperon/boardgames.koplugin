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
    -- Délai MINIMUM de rendu du coup (ms) : si le moteur a répondu plus vite,
    -- le rappel est différé d'autant pour un rendu plus « humain ». Un calcul
    -- plus long que ce délai n'est jamais retardé.
    delai_min: opts.delai_min or 300
    -- Un moteur tue pendant une reflexion (SIGKILL, crash) est relance UNE fois
    -- et la recherche est renvoyee : KOReader ne meurt pas avec son enfant.
    relances: if opts.relances == nil then 1 else opts.relances
    relances_faites: 0
    horloge: opts.horloge
    -- Position de la recherche en cours, gardee pour la rejouer apres relance.
    coups_ref: nil
    fen_ref: nil
    chess960_ref: false
    debut: nil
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
  -- Horloge murale en ms (`ui/time` de KOReader, sinon repli), injectable.
  _horloge: =>
    return @horloge if @horloge
    @horloge = do
      ok, time = pcall require, "ui/time"
      if ok and time and time.now and time.to_ms
        -> time.to_ms time.now!
      else
        -> os.time! * 1000 + (os.clock! % 1) * 1000
    @horloge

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
    @relances_faites = 0
    @debut = (@_horloge!)!
    @coups_ref = (position and position.coups_uci) or {}
    @fen_ref = position and position.fen
    @chess960_ref = (position and position.chess960) and true or false
    @lancer_recherche!
    true

  -- Envoie l'etat complet au moteur courant. Utilise au depart et apres une
  -- relance : un nouveau processus n'a ni l'option Chess960 ni la position.
  lancer_recherche: =>
    @uci\chess960 @chess960_ref
    @uci\position @coups_ref, @fen_ref
    @uci\chercher!
    @planifier!
    true

  -- L'enfant est mort (tube ferme ou waitpid) : on reap le transport SANS lui
  -- envoyer `quit` (ecrire sur un tube ferme risquerait un SIGPIPE), on ouvre
  -- un nouveau processus et on rejoue la meme recherche. Au plus `relances`
  -- fois : un moteur qui meurt en boucle ne doit pas bloquer la partie.
  redemarrer: =>
    if @transport and @transport.fermer
      @transport\fermer!
    @uci, @transport, @prete = nil, nil, false
    ok, err = @demarrer!
    unless ok
      @rendre nil
      return false
    @sondages = 0
    @lancer_recherche!
    ok, logger = pcall require, "logger"
    if ok and logger and logger.warn
      logger.warn "adversaire UCI : moteur relance apres la mort du processus"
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
      @rendre coup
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

  -- Remet le coup au rappel, en le différant jusqu'à `delai_min` si le moteur
  -- a répondu plus vite (rendu plus « humain »).
  rendre: (coup) =>
    r, @rappel = @rappel, nil
    return unless r
    duree = math.floor((@_horloge!)! - @debut)
    if @delai_min > 0 and duree < @delai_min
      reste = @delai_min - duree
      action = -> @_rendre r, coup, duree, reste
      @tache = action
      if @uimanager
        @uimanager\scheduleIn reste / 1000, action
      else
        @_rendre r, coup, duree, 0
    else
      @_rendre r, coup, duree, 0

  -- Appelle le rappel et journalise durée réelle + délai ajouté. Ne fait rien
  -- après annulation (tâche déplanifiée).
  _rendre: (r, coup, duree, delai_ajoute) =>
    @tache = nil
    return if @annule
    ok, logger = pcall require, "logger"
    if ok and logger
      msg = "adversaire : coup rendu en #{duree} ms"
      msg ..= " (delai ajoute #{delai_ajoute} ms)" if delai_ajoute > 0
      logger.dbg msg
    r coup
}

AdversaireUci
