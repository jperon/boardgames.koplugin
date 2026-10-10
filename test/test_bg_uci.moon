helpers = require "test.helpers"
Uci = require "bg_uci"
FauxMoteur = require "test.faux_moteur"
ffi = require "ffi"
lfs = require "lfs"

results = {}
push = (v) -> results[#results + 1] = v

derniere = (m) -> m.envoyees[#m.envoyees]

-- Faux binaire UCI minimal (sh) : répond uciok/readyok/bestmove e2e4.
moteur_factice = [[#!/bin/sh
while read ligne; do
  case "$ligne" in
    uci) echo "id name Faux Moteur"; echo "uciok" ;;
    isready) echo "readyok" ;;
    go*) echo "bestmove e2e4" ;;
    quit) exit 0 ;;
  esac
done
]]

dossier_temporaire = ->
  base = "/tmp/test_bg_uci_#{os.time!}_#{math.random 1, 1000000}"
  os.execute "mkdir -p '#{base}'"
  base

ecrire_binaire = (chemin, contenu, executable=true) ->
  parent = chemin\match "^(.*)/[^/]+$"
  os.execute "mkdir -p '#{parent}'" if parent
  f = io.open chemin, "w"
  f\write contenu
  f\close!
  os.execute "chmod #{executable and "755" or "644"} '#{chemin}'"

avec_repertoire = (base, fn) ->
  ancien = lfs.currentdir!
  lfs.chdir base
  ok, err = pcall fn
  lfs.chdir ancien
  error err unless ok


trouver_chemin = (nom) ->
  chemin_path = os.getenv("PATH") or ""
  for rep in chemin_path\gmatch "[^:]+"
    p = "#{rep}/#{nom}"
    f = io.open p, "rb"
    if f
      f\close!
      return p
  nil

push helpers.runTest "poignée de main : uci puis uciok et readyok", ->
  m = FauxMoteur.nouveau!
  u = Uci.nouveau m
  helpers.assertTrue u\demarrer!, "demarrer! doit renvoyer vrai"
  helpers.assertTrue u.uciok, "uciok doit être posé"
  helpers.assertTrue u.readyok, "readyok doit être posé"
  helpers.assertEqual m.envoyees[1], "uci"
  helpers.assertEqual m.envoyees[2], "isready"

push helpers.runTest "niveau 1 : Skill Level 0, movetime 100", ->
  m = FauxMoteur.nouveau!
  u = Uci.nouveau m
  u\demarrer!
  u\niveau 1
  helpers.assertEqual derniere(m), "setoption name Skill Level value 0"
  u\chercher!
  helpers.assertEqual derniere(m), "go movetime 100"

push helpers.runTest "niveau 5 : Skill Level 8 (plancher du calcul), movetime 500", ->
  m = FauxMoteur.nouveau!
  u = Uci.nouveau m
  u\demarrer!
  u\niveau 5
  helpers.assertEqual derniere(m), "setoption name Skill Level value 8"
  u\chercher!
  helpers.assertEqual derniere(m), "go movetime 500"

push helpers.runTest "niveau 10 : Skill Level 20, movetime 1000", ->
  m = FauxMoteur.nouveau!
  u = Uci.nouveau m
  u\demarrer!
  u\niveau 10
  helpers.assertEqual derniere(m), "setoption name Skill Level value 20"
  u\chercher!
  helpers.assertEqual derniere(m), "go movetime 1000"

push helpers.runTest "position startpos avec les coups", ->
  m = FauxMoteur.nouveau!
  u = Uci.nouveau m
  u\position {"e2e4", "e7e5"}
  helpers.assertEqual derniere(m), "position startpos moves e2e4 e7e5"

push helpers.runTest "position startpos seule (aucun coup)", ->
  m = FauxMoteur.nouveau!
  u = Uci.nouveau m
  u\position {}
  helpers.assertEqual derniere(m), "position startpos"
  u\position!
  helpers.assertEqual derniere(m), "position startpos"

push helpers.runTest "position fen avec coups", ->
  m = FauxMoteur.nouveau!
  u = Uci.nouveau m
  fen = "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1"
  u\position {"e2e4"}, fen
  helpers.assertEqual derniere(m), "position fen #{fen} moves e2e4"

push helpers.runTest "sonder! : nil tant que bestmove absent, puis e2e4", ->
  m = FauxMoteur.nouveau!
  u = Uci.nouveau m
  u\demarrer!
  helpers.assertEqual u\sonder!, nil, "aucun bestmove avant go"
  u\position {"e2e4"}
  helpers.assertEqual u\sonder!, nil
  u\chercher!
  helpers.assertEqual u\sonder!, "e2e4"
  helpers.assertEqual u\sonder!, nil, "bestmove consommé : second appel à nil"

push helpers.runTest "bestmove (none) : renvoie nil sans erreur", ->
  m = FauxMoteur.nouveau meilleur_coup: "(none)"
  u = Uci.nouveau m
  u\demarrer!
  u\chercher!
  helpers.assertEqual u\sonder!, nil

push helpers.runTest "chercher! écarte un bestmove antérieur non consommé", ->
  m = FauxMoteur.nouveau ignorer_go: true
  u = Uci.nouveau m
  u\demarrer!
  m\pousser "bestmove z9z9"
  u\chercher!
  helpers.assertEqual u\sonder!, nil, "le bestmove obsolète ne doit pas être rendu"

push helpers.runTest "lignes coupées ou inconnues : ignorées sans erreur", ->
  m = FauxMoteur.nouveau!
  u = Uci.nouveau m
  u\demarrer!
  m\pousser "bestmo"
  m\pousser "bestmove"
  m\pousser "bestmove "
  m\pousser "id name"
  m\pousser "option name Foo type spin default"
  m\pousser ""
  m\pousser "     "
  helpers.assertEqual u\sonder!, nil, "aucun coup tant que bestmove est incomplet"
  m\pousser "bestmove d7d5 ponder g8f6"
  helpers.assertEqual u\sonder!, "d7d5"

push helpers.runTest "arreter! : envoie quit puis ferme (idempotent)", ->
  m = FauxMoteur.nouveau!
  u = Uci.nouveau m
  u\demarrer!
  u\arreter!
  helpers.assertEqual derniere(m), "quit"
  helpers.assertTrue m.ferme, "le transport doit être fermé"
  helpers.assertEqual #m.envoyees, 3, "uci, isready, quit"
  helpers.assertEqual u\sonder!, nil, "sonder! après fermeture ne doit pas planter"
  u\arreter!
  helpers.assertEqual #m.envoyees, 3, "arreter! deux fois = un seul quit"

push helpers.runTest "localiser_binaire : un chemin ou nil, sans erreur", ->
  b = Uci.localiser_binaire!
  helpers.assertTrue b == nil or type(b) == "string", "attendu chemin ou nil, obtenu #{type b}"

push helpers.runTest "transport réel : fork/exec/pipe non bloquant (cat)", ->
  chemin = trouver_chemin "cat"
  unless chemin
    print "(cat introuvable : test sauté)"
    return
  t, err = Uci.transport_processus chemin
  helpers.assertTrue type(t) == "table", "transport_processus a échoué : #{tostring err}"
  t\ecrire "uci"
  lignes = {}
  essais = 0
  while #lignes == 0 and essais < 500
    for l in *t\lire!
      lignes[#lignes + 1] = l
    essais += 1
    if #lignes == 0
      pcall -> ffi.C.usleep 10000
  helpers.assertEqual lignes[1], "uci", "cat doit renvoyer la ligne écrite"
  reste = t\lire!
  helpers.assertEqual #reste, 0, "aucune autre ligne attendue"
  t\fermer!
  helpers.assertTrue t.ferme
  helpers.assertEqual t.pid, nil, "le fils doit être réapé (pas d'orphelin)"
  apres = t\lire!
  helpers.assertEqual #apres, 0, "lire! après fermer! renvoie {}"

push helpers.runTest "emplacements! : liste les chemins essayés (dont resources/bin/stockfish)", ->
  liste = Uci.emplacements!
  helpers.assertEqual type(liste), "table", "emplacements! doit renvoyer une liste"
  trouve = false
  for e in *liste
    trouve = true if e == "resources/bin/stockfish"
  helpers.assertTrue trouve, "resources/bin/stockfish absent de la liste"
  trouve = false
  for e in *liste
    trouve = true if e == "stockfish"
  helpers.assertTrue trouve, "stockfish absent de la liste"

push helpers.runTest "localiser_binaire! : nom relatif sans / puis transport réel (défaut 1)", ->
  base = dossier_temporaire!
  ecrire_binaire "#{base}/stockfish", moteur_factice
  avec_repertoire base, ->
    c = Uci.localiser_binaire!
    helpers.assertEqual c, "stockfish", "candidat relatif sans / attendu"
    t, err = Uci.transport_processus c
    helpers.assertTrue type(t) == "table", "transport_processus a échoué : #{tostring err}"
    u = Uci.nouveau t
    demarre, derr = u\demarrer!
    helpers.assertTrue demarre, "démarrage du moteur : #{tostring derr}"
    u\position {"e2e4"}
    u\chercher!
    coup = nil
    essais = 0
    while coup == nil and essais < 1000
      coup = u\sonder!
      pcall -> ffi.C.usleep 10000
      essais += 1
    helpers.assertEqual coup, "e2e4", "bestmove attendu du moteur réel"
    u\arreter!
    helpers.assertTrue t.ferme, "transport fermé"

push helpers.runTest "localiser_binaire! : candidat non exécutable ignoré", ->
  base = dossier_temporaire!
  ecrire_binaire "#{base}/stockfish", moteur_factice, false
  avec_repertoire base, ->
    helpers.assertEqual Uci.localiser_binaire!, nil, "un fichier non exécutable doit être sauté"

push helpers.runTest "localiser_binaire! : ordre des candidats respecté", ->
  base = dossier_temporaire!
  ecrire_binaire "#{base}/resources/bin/stockfish", moteur_factice
  ecrire_binaire "#{base}/stockfish", moteur_factice
  ecrire_binaire "#{base}/koreader/stockfish", moteur_factice
  avec_repertoire base, ->
    helpers.assertEqual Uci.localiser_binaire!, "resources/bin/stockfish", "resources/bin en tête"
    os.remove "#{base}/resources/bin/stockfish"
    helpers.assertEqual Uci.localiser_binaire!, "stockfish", "stockfish ensuite"
    os.remove "#{base}/stockfish"
    helpers.assertEqual Uci.localiser_binaire!, "koreader/stockfish", "koreader/stockfish en dernier"

os.exit 1 if not helpers.report results
print "All tests passed"
