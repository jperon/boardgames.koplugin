-- bg_eval_uci.moon
-- Evaluateur Stockfish des positions d'echecs, pour l'analyse de parties.
-- Meme contrat que bg_eval_search, defini dans bg_analyse.moon :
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
-- Tout le dialogue UCI est dans bg_uci_session.moon (envoi, lecture, sondages,
-- delais, relance, erreurs, arret) : ce module ne fournit que la traduction des
-- `info` en resultat et le choix `go depth` / `go movetime`.

Session = require "bg_uci_session"
Analyse = require "bg_analyse"

EvalUci = {}

-- Profondeur par defaut (`go depth`) : 16 — Stockfish 11 sous-estime la
-- position de la partie de l'Opéra à 12 (cp -161 vs -1353 à 16).
PROFONDEUR_DEFAUT = 16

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
  -- Non bloquant : prepare la position, lance `go depth d` (ou `go movetime`)
  -- et planifie les sondages. `rappel(resultat)` est appele UNE fois dans la
  -- boucle UIManager ; `resultat` vaut nil si le moteur n'a pas repondu a
  -- temps. Renvoie false + message si le moteur n'a pas demarre.
  evaluer: (demande, rappel) =>
    return nil, "moteur non démarré" unless @demarrer!
    @demande_ref = demande
    @lancer rappel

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
}
-- `demarrer`, `disponible`, `annuler`, `fermer`, `planifier`, `sonder` et
-- `rendre` viennent de la session partagée.
setmetatable EvalUci.methodes, __index: Session.methodes

EvalUci.nouveau = (opts={}) ->
  e = Session.nouveau {
    chemin: opts.chemin
    uimanager: opts.uimanager
    transport: opts.transport
    uci: opts.uci
    intervalle: opts.intervalle
    max_sondages: opts.max_sondages
    relances: opts.relances
    -- Envoie la position et relance `go` sur le moteur courant. Republie apres
    -- une relocation : le nouveau processus n'a ni MultiPV ni la position.
    preparer: =>
      demande = @demande_ref
      coups = (demande and demande.coups_uci) or {}
      -- La session d'analyse et le Fond transmettent la position dans
      -- `demande.position` (le `def.position_ia` du jeu) : elle porte la FEN de
      -- depart et le mode Chess960 aux echecs.
      position = demande and demande.position
      fen = demande and demande.fen
      if fen == nil and type(position) == "table"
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
    traiter: (coup) =>
      return nil unless coup != nil or @uci\fin!
      @resultat coup
    livrer: (r, resultat) =>
      ok, logger = pcall require, "logger"
      if ok and logger and logger.dbg
        if resultat
          logger.dbg "analyse : wp #{tostring resultat.wp}, meilleur #{tostring resultat.meilleur}"
        else
          logger.dbg "analyse : le moteur n'a pas répondu"
      r resultat
  }
  e.profondeur = opts.profondeur or PROFONDEUR_DEFAUT
  e.temps = opts.temps
  e.multipv = opts.multipv or 2
  e.demande_ref = nil
  setmetatable e, __index: EvalUci.methodes
  e

EvalUci
