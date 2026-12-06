-- Tests du contrôleur adversaire_uci, avec un faux moteur (test/faux_moteur)
-- et un faux UIManager (test/faux_uimanager). Aucun KOReader requis.
helpers = require "test.helpers"
Uci = require "bg_uci"
AdversaireUci = require "adversaire_uci"
FauxMoteur = require "test.faux_moteur"
FauxUIManager = require "test.faux_uimanager"

results = {}
push = (v) -> results[#results + 1] = v

derniere = (m) -> m.envoyees[#m.envoyees]

nouveau = (opts={}) ->
  m = FauxMoteur.nouveau opts.faux or {}
  um = FauxUIManager.nouveau!
  adv = AdversaireUci.nouveau {
    niveau: opts.niveau or 5
    uimanager: um
    transport: m
    max_sondages: opts.max_sondages
    horloge: opts.horloge
    delai_min: opts.delai_min
  }
  {m, um, adv}

push helpers.runTest "démarrage : poignée de main et niveau appliqué", ->
  {m, um, adv} = nouveau!
  ok, err = adv\demarrer!
  helpers.assertTrue ok, "demarrer doit réussir : #{err}"
  helpers.assertTrue adv\disponible!, "le contrôleur doit être prêt"
  helpers.assertTrue adv.uci.uciok, "uciok reçu"
  helpers.assertEqual derniere(m), "setoption name Skill Level value 8"
  -- démarrer une seconde fois ne renvoie pas de commande
  adv\demarrer!
  helpers.assertEqual derniere(m), "setoption name Skill Level value 8"

push helpers.runTest "reflechir : position + go, rappel une seule fois", ->
  {m, um, adv} = nouveau delai_min: 0
  adv\demarrer!
  coups = {}
  adv\reflechir {coups_uci: {"e2e4", "e7e5"}}, (c) -> coups[#coups + 1] = c
  helpers.assertEqual derniere(m), "go movetime 500"
  n = um\avancer!
  helpers.assertEqual n, 1, "un seul sondage planifié"
  helpers.assertEqual #coups, 1, "le rappel est appelé exactement une fois"
  helpers.assertEqual coups[1], "e2e4"
  -- la position envoyée contient bien les coups
  trouve = false
  for l in *m.envoyees
    trouve = true if l == "position startpos moves e2e4 e7e5"
  helpers.assertTrue trouve, "position startpos moves ... doit être envoyée"

push helpers.runTest "reflechir : fen transmise si fournie", ->
  {m, um, adv} = nouveau!
  adv\demarrer!
  adv\reflechir {coups_uci: {}, fen: "8/8/8/8/8/8/8/8 w - - 0 1"}, ->
  trouve = false
  for l in *m.envoyees
    trouve = true if l == "position fen 8/8/8/8/8/8/8/8 w - - 0 1"
  helpers.assertTrue trouve, "position fen ... doit être envoyée"

push helpers.runTest "planifier : intervalle en SECONDES (<= 0.1)", ->
  {m, um, adv} = nouveau!
  adv\demarrer!
  adv\reflechir {coups_uci: {}}, ->
  helpers.assertEqual #um.planifies, 1, "un sondage planifié"
  delai = um.planifies[1].delai
  helpers.assertTrue delai <= 0.1, "délai en secondes attendu (<= 0.1), obtenu #{delai}"

push helpers.runTest "annuler! : aucun rappel, tâches déplanifiées", ->
  {m, um, adv} = nouveau!
  adv\demarrer!
  coups = {}
  adv\reflechir {coups_uci: {}}, (c) -> coups[#coups + 1] = c
  adv\annuler!
  helpers.assertEqual #um.planifies, 0, "aucune tâche ne doit rester planifiée"
  um\avancer!
  helpers.assertEqual #coups, 0, "annuler! ne doit pas appeler le rappel"

push helpers.runTest "aucune réponse : rappel(nil) après max_sondages", ->
  {m, um, adv} = nouveau faux: {meilleur_coup: "(none)"}, max_sondages: 3
  adv\demarrer!
  appels = 0
  valeur = "jamais"
  adv\reflechir {coups_uci: {}}, (c) ->
    appels += 1
    valeur = c
  um\avancer!
  helpers.assertEqual appels, 1, "le rappel est appelé une fois"
  helpers.assertEqual valeur, nil, "coup nil en l'absence de réponse"

push helpers.runTest "fermer! : quit, transport fermé, idempotent", ->
  {m, um, adv} = nouveau!
  adv\demarrer!
  adv\reflechir {coups_uci: {}}, ->
  adv\fermer!
  helpers.assertTrue m.ferme, "le transport doit être fermé"
  helpers.assertFalse adv\disponible!, "plus prêt après fermeture"
  helpers.assertEqual #um.planifies, 0, "aucune tâche après fermeture"
  adv\fermer!
  helpers.assertTrue m.ferme

push helpers.runTest "sans binaire : demarrer échoue proprement", ->
  um = FauxUIManager.nouveau!
  adv = AdversaireUci.nouveau {niveau: 3, uimanager: um}
  if adv.chemin
    print "(binaire Stockfish trouvé dans le dépôt : test sauté)"
    return
  ok, err = adv\demarrer!
  helpers.assertFalse ok
  helpers.assertTrue err, "un message doit expliquer l'absence de moteur"
  helpers.assertFalse adv\disponible!

-- Test d'intégration réel, hors suite rapide : à activer avec
-- SF_STOCKFISH=/chemin/vers/stockfish. Joue 10 demi-coups (5 coups humains
-- simulés) contre Stockfish niveau 3 ; chaque réponse de la machine est
-- convertie puis acceptée par bg_echecs.moon.
push helpers.runTest "intégration réelle Stockfish (SF_STOCKFISH)", ->
  chemin = os.getenv "SF_STOCKFISH"
  unless chemin
    print "(SF_STOCKFISH non défini : test d'intégration sauté)"
    return
  ffi = require "ffi"
  jeu = require "bg_echecs"
  CoupsUci = require "coups_uci"
  file = {}
  um = {
    scheduleIn: (delai, fn) =>
      file[#file + 1] = fn
      fn
    unschedule: (fn) =>
      file = [f for f in *file when f != fn]
    setDirty: -> true
    close: -> true
  }
  adv = AdversaireUci.nouveau {niveau: 3, chemin: chemin, uimanager: um}
  ok, err = adv\demarrer!
  helpers.assertTrue ok, "démarrage Stockfish : #{err}"
  jeu\commencer!
  coups = {}
  for coup_h in *{"e2e4", "g1f3", "f1c4", "b1c3", "d2d3"}
    okh, errh = CoupsUci.appliquer jeu, coup_h
    helpers.assertTrue okh, "coup humain #{coup_h} refusé : #{errh}"
    coups[#coups + 1] = coup_h
    rep = nil
    adv\reflechir {coups_uci: coups, fen: nil}, (c) -> rep = c
    garde = 0
    while rep == nil and garde < 5000
      taches = file
      file = {}
      f! for f in *taches
      if rep == nil
        pcall -> ffi.C.usleep 10000
      garde += 1
    helpers.assertTrue rep, "réponse de la machine attendue"
    okm, errm = CoupsUci.appliquer jeu, rep
    helpers.assertTrue okm, "coup machine #{rep} refusé : #{errm}"
    coups[#coups + 1] = rep
  helpers.assertEqual #coups, 10, "10 demi-coups joués"
  adv\fermer!
  helpers.assertFalse adv\disponible!

-- ---------------------------------------------------------------------------
-- delai_min : délai minimum de rendu du coup (rendu plus « humain »).
-- ---------------------------------------------------------------------------

push helpers.runTest "delai_min : coup rapide rendu après 300 ms, pas avant", ->
  t = 0
  {m, um, adv} = nouveau horloge: (-> t), delai_min: 300
  adv\demarrer!
  appels = 0
  adv\reflechir {coups_uci: {}}, (c) -> appels += 1
  um\avancer_temps 0.05   -- 1er sondage : le moteur répond (0 ms de réflexion)
  helpers.assertEqual appels, 0, "aucun rappel avant le délai"
  helpers.assertEqual um\pending!, 1, "le rappel différé est planifié"
  um\avancer_temps 0.29   -- 0,34 s < 0,35 s (0,05 + 0,30)
  helpers.assertEqual appels, 0, "toujours rien avant 300 ms"
  um\avancer_temps 0.02   -- 0,36 s >= 0,35 s
  helpers.assertEqual appels, 1, "rappel après 300 ms"
  helpers.assertEqual um\pending!, 0, "plus aucune tâche"

push helpers.runTest "delai_min : coup lent (> delai_min) rendu sans délai", ->
  t = 0
  {m, um, adv} = nouveau horloge: (-> t), delai_min: 300
  adv\demarrer!
  appels = 0
  adv\reflechir {coups_uci: {}}, (c) -> appels += 1
  t = 500                 -- le moteur a mis 500 ms
  um\avancer_temps 0.05
  helpers.assertEqual appels, 1, "rappel immédiat (durée >= delai_min)"
  helpers.assertEqual um\pending!, 0, "aucune tâche différée"

push helpers.runTest "delai_min : annuler pendant le délai -> aucun rappel", ->
  t = 0
  {m, um, adv} = nouveau horloge: (-> t), delai_min: 300
  adv\demarrer!
  appels = 0
  adv\reflechir {coups_uci: {}}, (c) -> appels += 1
  um\avancer_temps 0.05
  helpers.assertEqual um\pending!, 1, "rappel différé en attente"
  adv\annuler!
  helpers.assertEqual um\pending!, 0, "tâche différée déplanifiée"
  um\avancer_temps 1
  helpers.assertEqual appels, 0, "aucun rappel après annulation"

push helpers.runTest "delai_min : fermer pendant le délai -> aucun rappel", ->
  t = 0
  {m, um, adv} = nouveau horloge: (-> t), delai_min: 300
  adv\demarrer!
  appels = 0
  adv\reflechir {coups_uci: {}}, (c) -> appels += 1
  um\avancer_temps 0.05
  adv\fermer!
  helpers.assertEqual um\pending!, 0, "tâche différée déplanifiée par fermer"
  um\avancer_temps 1
  helpers.assertEqual appels, 0, "aucun rappel après fermeture"

push helpers.runTest "delai_min 0 : comportement actuel (rappel immédiat)", ->
  {m, um, adv} = nouveau delai_min: 0
  adv\demarrer!
  appels = 0
  adv\reflechir {coups_uci: {}}, (c) -> appels += 1
  um\avancer_temps 0.05
  helpers.assertEqual appels, 1, "rappel immédiat sans délai"
  helpers.assertEqual um\pending!, 0, "aucune tâche différée"

push helpers.runTest "mort du moteur : relance unique, meme position rejouee", ->
  m1 = FauxMoteur.nouveau {ignorer_go: true}
  m1.mort = -> true                    -- fils tue pendant la recherche
  m2 = FauxMoteur.nouveau!
  um = FauxUIManager.nouveau!
  fabriques = 0
  ancien_transport = Uci.transport_processus
  ok, err = pcall ->
    Uci.transport_processus = (chemin) ->
      fabriques += 1
      fabriques == 1 and m1 or m2
    adv = AdversaireUci.nouveau {
      niveau: 5
      chemin: "/faux/stockfish"
      uimanager: um
      delai_min: 0
      max_sondages: 20
    }
    helpers.assertTrue adv\demarrer!
    coups = {}
    adv\reflechir {coups_uci: {"e2e4"}}, (c) -> coups[#coups + 1] = c
    -- Le premier sondage voit le fils mort : relance puis rejoue la recherche ;
    -- le faux UIManager draine aussi le sondage du nouveau moteur.
    um\avancer!
    helpers.assertEqual fabriques, 2, "exactement UN nouveau processus"
    helpers.assertTrue m1.ferme, "l'ancien transport est referme"
    helpers.assertFalse m2.ferme, "le nouveau moteur est vivant"
    helpers.assertEqual coups[1], "e2e4", "le coup rendu vient du moteur relance"
    trouve = false
    for l in *m2.envoyees
      trouve = true if l == "position startpos moves e2e4"
    helpers.assertTrue trouve, "la position de la recherche doit etre rejouee"
    adv\fermer!
  Uci.transport_processus = ancien_transport
  error err unless ok

os.exit 1 if not helpers.report results
print "All tests passed"
