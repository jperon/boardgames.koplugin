-- Tests du contrôleur adversaire_uci, avec un faux moteur (test/faux_moteur)
-- et un faux UIManager (test/faux_uimanager). Aucun KOReader requis.
helpers = require "test.helpers"
Uci = require "uci"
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
  {m, um, adv} = nouveau!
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

os.exit 1 if not helpers.report results
print "All tests passed"
