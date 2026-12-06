-- Session UCI PARTAGÉE : l'unique chemin de dialogue avec Stockfish.
--
-- `adversaire_uci` (coup de la machine) et `bg_eval_uci` (analyse de parties)
-- ont exactement le même cycle de vie : démarrage du processus, poignée de
-- main, envoi de la position et de `go`, sondages planifiés, détection de la
-- mort du fils et relance, délai de rendu, annulation et arrêt propre. Tout ce
-- cycle est ici, une seule fois. Les deux clients ne fournissent que :
--
--   apres_demarrage  -- options propres au client (niveau de l'adversaire)
--   preparer         -- setoptions + position + go (le client planifie aussi)
--   traiter (coup)   -- résultat dès que la recherche est finie, nil sinon
--   livrer (r, rés, duree, delai_ajoute) -- rappel du client, journalisation
--
-- L'ordonnanceur est injectable (test/faux_uimanager.moon) et rien de
-- KOReader n'est requis hors de sa recherche par défaut.

Uci = require "bg_uci"

defaut_uimanager = ->
  ok, u = pcall require, "ui/uimanager"
  ok and u or nil

Session = {}

Session.nouveau = (opts={}) ->
  s = {
    chemin: opts.chemin or Uci.localiser_binaire!
    uimanager: opts.uimanager or defaut_uimanager!
    -- Intervalle entre deux sondages (s) et nombre maximal de sondages avant
    -- d'abandonner une recherche sans réponse.
    intervalle: opts.intervalle or 0.05
    max_sondages: opts.max_sondages or 400
    -- Un moteur tué pendant une recherche (SIGKILL, crash) est relancé UNE fois
    -- et la recherche est renvoyée : KOReader ne meurt pas avec son enfant.
    relances: if opts.relances == nil then 1 else opts.relances
    relances_faites: 0
    -- Délai MINIMUM de rendu (ms) : si le moteur a répondu plus vite, le rappel
    -- est différé d'autant pour un rendu plus « humain ». Un calcul plus long
    -- que ce délai n'est jamais retardé (0 désactive).
    delai_min: opts.delai_min or 0
    horloge: opts.horloge
    uci: opts.uci
    transport: opts.transport
    prete: false
    annule: false
    tache: nil
    rappel: nil
    sondages: 0
    debut: nil
    -- Crochets des clients (fonctions simples appelées sur la session).
    apres_demarrage: opts.apres_demarrage
    preparer: opts.preparer
    traiter: opts.traiter
    livrer: opts.livrer
  }
  setmetatable s, __index: Session.methodes
  s

Session.methodes = {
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

  -- Démarre le processus Stockfish et fait la poignée de main UCI, puis passe
  -- les options propres au client. Renvoie true, ou nil + message. Idempotent.
  demarrer: =>
    return true if @prete
    if @uci
      @prete = true
      @apres_demarrage! if @apres_demarrage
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
    @apres_demarrage! if @apres_demarrage
    @prete = true
    true

  disponible: => @prete and @uci != nil

  -- Point d'entrée commun : remet l'état d'une recherche puis demande au client
  -- de préparer la position et de lancer `go` (son crochet appelle planifier).
  lancer: (rappel) =>
    @annuler!
    @annule = false
    @rappel = rappel
    @sondages = 0
    @relances_faites = 0
    @debut = (@_horloge!)!
    @preparer!
    true

  -- L'enfant est mort (tube fermé ou waitpid) : on reap le transport SANS lui
  -- envoyer `quit` (écrire sur un tube fermé risquerait un SIGPIPE), on ouvre
  -- un nouveau processus et on rejoue la même recherche. Au plus `relances`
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
    @preparer!
    ok, logger = pcall require, "logger"
    if ok and logger and logger.warn
      logger.warn "moteur relance apres la mort du processus"
    true

  -- Abandonne la recherche en cours, sans rappel. Idempotent.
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

  -- Un sondage : le client décide (`traiter`) si la recherche est finie.
  -- Sinon on vérifie la mort du fils, puis on replanifie ou on abandonne
  -- après `max_sondages`. Le même chemin sert à l'adversaire et à l'analyse.
  sonder: =>
    return if @annule or not @uci
    @tache = nil
    coup = @uci\sonder!
    resultat = @traiter and @traiter(coup)
    if resultat != nil
      @rendre resultat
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

  -- Remet le résultat au rappel, en le différant jusqu'à `delai_min` si le
  -- moteur a répondu plus vite (rendu plus « humain »).
  rendre: (resultat) =>
    r, @rappel = @rappel, nil
    return unless r
    duree = math.floor((@_horloge!)! - @debut)
    if @delai_min > 0 and duree < @delai_min
      reste = @delai_min - duree
      action = -> @_livrer r, resultat, duree, reste
      @tache = action
      if @uimanager
        @uimanager\scheduleIn reste / 1000, action
      else
        @_livrer r, resultat, duree, 0
    else
      @_livrer r, resultat, duree, 0

  -- Appelle le client et journalise ; ne fait rien après annulation (tâche
  -- déplanifiée).
  _livrer: (r, resultat, duree, delai_ajoute) =>
    @tache = nil
    return if @annule
    if @livrer
      @livrer r, resultat, duree, delai_ajoute
    else
      r resultat
}

Session
