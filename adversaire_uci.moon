-- Contrôleur d'adversaire Stockfish (échecs), branché sur le client UCI.
-- Même interface que adversaire.moon (agent U1) :
--   adv = AdversaireUci.nouveau {niveau: n, chemin: "..."}
--   adv\reflechir position, rappel   -- non bloquant, rappel(coup) une fois
--   adv\annuler!                     -- abandonne, sans rappel
--   adv\fermer!                      -- libère le moteur, idempotent
-- `position` = {coups_uci: {"e2e4", ...}, fen: nil|"...", chess960: bool}.
--
-- Tout le dialogue UCI est dans bg_uci_session.moon (envoi, lecture, sondages,
-- délais, relance, erreurs, arrêt) : ce module n'ajoute que ce qui est propre
-- au coup de la machine — le niveau, l'option Chess960, `go movetime` et le
-- délai minimum de rendu.

Session = require "bg_uci_session"

AdversaireUci = {}

AdversaireUci.methodes = {
  -- Non bloquant : prépare la position, lance `go movetime` et planifie les
  -- sondages. `rappel(coup)` est appelé une fois dans la boucle UIManager ;
  -- `coup` vaut nil si le moteur n'a pas répondu à temps.
  reflechir: (position, rappel) =>
    return nil, "moteur non démarré" unless @disponible!
    @coups_ref = (position and position.coups_uci) or {}
    @fen_ref = position and position.fen
    @chess960_ref = (position and position.chess960) and true or false
    @lancer rappel
}
-- `demarrer`, `disponible`, `annuler`, `fermer`, `planifier`, `sonder` et
-- `rendre` viennent de la session partagée.
setmetatable AdversaireUci.methodes, __index: Session.methodes

AdversaireUci.nouveau = (opts={}) ->
  a = Session.nouveau {
    chemin: opts.chemin
    uimanager: opts.uimanager
    transport: opts.transport
    uci: opts.uci
    intervalle: opts.intervalle
    max_sondages: opts.max_sondages
    relances: opts.relances
    horloge: opts.horloge
    delai_min: opts.delai_min or 300
    apres_demarrage: =>
      @uci\niveau @niveau
    -- Envoie l'état complet au moteur courant. Utilisé au départ et après une
    -- relance : un nouveau processus n'a ni l'option Chess960 ni la position.
    preparer: =>
      @uci\chess960 @chess960_ref
      @uci\position @coups_ref, @fen_ref
      @uci\chercher!
      @planifier!
    traiter: (coup) => coup
    livrer: (r, coup, duree, delai_ajoute) =>
      ok, logger = pcall require, "logger"
      if ok and logger and logger.dbg
        msg = "adversaire : coup rendu en #{duree} ms"
        msg ..= " (delai ajoute #{delai_ajoute} ms)" if delai_ajoute > 0
        logger.dbg msg
      r coup
  }
  a.niveau = opts.niveau or 5
  a.coups_ref = nil
  a.fen_ref = nil
  a.chess960_ref = false
  setmetatable a, __index: AdversaireUci.methodes
  a

AdversaireUci
