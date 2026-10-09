-- Faux moteur UCI scripté : transport attendu par Uci.nouveau.
--   m\ecrire ligne        -- enregistre la commande et pousse la réponse scriptée
--   m\lire!               -- lignes disponibles ({} sinon, jamais bloquant)
--   m\fermer!
--   m\pousser ligne       -- injecte une ligne arbitraire (tests de robustesse)
-- Scripte : `uci` -> id name/id author/uciok, `isready` -> readyok,
-- `go ...` -> info puis `bestmove e2e4 ponder e7e5` (voir opts).
with {}
  .nouveau = (opts={}) ->
    m = {
      envoyees: {}
      file: {}
      ferme: false
      meilleur_coup: opts.meilleur_coup or "e2e4"
      ponder: opts.ponder
      ignorer_go: opts.ignorer_go or false
    }
    if m.ponder == nil and m.meilleur_coup != "(none)"
      m.ponder = "e7e5"
    setmetatable m, __index: .methodes
    m
  .methodes =
    ecrire: (ligne) =>
      @envoyees[#@envoyees + 1] = ligne
      return if @ferme
      commande = (ligne\match "^%s*(.-)%s*$") or ""
      if commande == "uci"
        @pousser "id name FauxMoteur 1.0"
        @pousser "id author tests"
        @pousser "uciok"
      elseif commande == "isready"
        @pousser "readyok"
      elseif (commande\match "^go") and not @ignorer_go
        @pousser "info depth 1 seldepth 1 nodes 42 time 10"
        @pousser @ligne_bestmove!
    pousser: (ligne) =>
      @file[#@file + 1] = ligne
    ligne_bestmove: =>
      if @ponder
        "bestmove #{@meilleur_coup} ponder #{@ponder}"
      else
        "bestmove #{@meilleur_coup}"
    lire: =>
      return {} if @ferme
      lignes = @file
      @file = {}
      lignes
    fermer: =>
      @ferme = true
