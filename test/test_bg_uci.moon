helpers = require "test.helpers"
Uci = require "bg_uci"
FauxMoteur = require "test.faux_moteur"
ffi = require "ffi"

results = {}
push = (v) -> results[#results + 1] = v

derniere = (m) -> m.envoyees[#m.envoyees]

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

os.exit 1 if not helpers.report results
print "All tests passed"
