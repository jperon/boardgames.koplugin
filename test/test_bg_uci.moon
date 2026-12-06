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

push helpers.runTest "niveau Elo 1800 : UCI_LimitStrength true puis UCI_Elo 1800 (aucun Skill Level)", ->
  m = FauxMoteur.nouveau!
  u = Uci.nouveau m
  u\demarrer!
  helpers.assertEqual u\niveau(1800), 1800, "renvoie l'Elo appliqué"
  helpers.assertEqual m.envoyees[#m.envoyees - 1], "setoption name UCI_LimitStrength value true"
  helpers.assertEqual m.envoyees[#m.envoyees], "setoption name UCI_Elo value 1800"
  for l in *m.envoyees
    helpers.assertFalse l\match("Skill Level") != nil, "aucun Skill Level en mode Elo : #{l}"
  helpers.assertEqual u.skill, nil, "champ skill remis à nil"
  u\chercher!
  helpers.assertEqual derniere(m), "go movetime 370", "movetime linéaire 1350->100 ms … 2850->1000 ms"

push helpers.runTest "niveau Elo hors plage : 100 -> 1350, 3000 -> 2850", ->
  m = FauxMoteur.nouveau!
  u = Uci.nouveau m
  u\demarrer!
  helpers.assertEqual u\niveau(100), 1350
  helpers.assertEqual m.envoyees[#m.envoyees], "setoption name UCI_Elo value 1350"
  helpers.assertEqual u.movetime, 100
  m = FauxMoteur.nouveau!
  u = Uci.nouveau m
  u\demarrer!
  helpers.assertEqual u\niveau(3000), 2850
  helpers.assertEqual m.envoyees[#m.envoyees], "setoption name UCI_Elo value 2850"
  helpers.assertEqual u.movetime, 1000

push helpers.runTest "niveau Elo puis 1..10 : retour au Skill Level, limite de force levée", ->
  m = FauxMoteur.nouveau!
  u = Uci.nouveau m
  u\demarrer!
  u\niveau 1800
  u\niveau 5
  -- UCI_LimitStrength est une option PERSISTANTE du moteur : la quitter sans
  -- remettre « false » laisserait la limite de force active, et le Skill Level
  -- serait alors ignoré par Stockfish.
  helpers.assertEqual m.envoyees[#m.envoyees - 1], "setoption name UCI_LimitStrength value false"
  helpers.assertEqual m.envoyees[#m.envoyees], "setoption name Skill Level value 8", "puis le Skill Level (niveau 5)"
  helpers.assertEqual u.elo, nil, "champ elo remis à nil"
  u\chercher!
  helpers.assertEqual derniere(m), "go movetime 500"
  -- Le moteur est désormais hors mode Elo : plus aucun UCI_Elo ne doit partir.
  for l in *{m.envoyees[i] for i = #m.envoyees - 2, #m.envoyees}
    helpers.assertFalse l\match("UCI_Elo") != nil, "aucun UCI_Elo au retour en 1..10 : #{l}"

push helpers.runTest "niveau 1..10 seul : Skill Level, aucun UCI_Elo (limite de force levée)", ->
  m = FauxMoteur.nouveau!
  u = Uci.nouveau m
  u\demarrer!
  u\niveau 7
  helpers.assertEqual m.envoyees[#m.envoyees - 1], "setoption name UCI_LimitStrength value false"
  helpers.assertEqual derniere(m), "setoption name Skill Level value 13"
  for l in *m.envoyees
    helpers.assertFalse l\match("UCI_Elo") != nil, "aucun UCI_Elo en mode Skill Level : #{l}"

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

-- --------------------------------------------------------------------------
-- Analyse des lignes `info` et MultiPV (Lot 3, analyse de parties).
-- Lignes COPIEES d'une exécution réelle de Stockfish 11 avec
-- « setoption name MultiPV value 2 » (1.e4 e5, profondeur 10).
-- --------------------------------------------------------------------------

INFO_1 = "info depth 10 seldepth 14 multipv 1 score cp 123 nodes 35404 nps 823348 tbhits 0 time 43 pv b1c3 g8f6 g1f3 d8e7 d2d3 b8c6 f1e2"
INFO_2 = "info depth 10 seldepth 15 multipv 2 score cp 112 nodes 35404 nps 823348 tbhits 0 time 43 pv g1f3 g8f6 b1c3 d8e7 f1e2 c7c6 d2d4 d7d5 e4d5"
INFO_SANS_MULTIPV = "info depth 8 seldepth 11 score cp 86 nodes 15487 nps 703954 tbhits 0 time 22 pv g1f3 b8c6 d2d4 e5d4"

push helpers.runTest "multipv : envoie setoption MultiPV et garde la valeur", ->
  m = FauxMoteur.nouveau!
  u = Uci.nouveau m
  u\demarrer!
  helpers.assertEqual u.nb_multipv, 1, "MultiPV vaut 1 par défaut"
  u\multipv 2
  helpers.assertEqual derniere(m), "setoption name MultiPV value 2"
  helpers.assertEqual u.nb_multipv, 2, "valeur mémorisée"
  u\multipv 3
  helpers.assertEqual derniere(m), "setoption name MultiPV value 3"

push helpers.runTest "chercher_profondeur : go depth d, sans toucher a chercher", ->
  m = FauxMoteur.nouveau!
  u = Uci.nouveau m
  u\demarrer!
  u\chercher_profondeur 8
  helpers.assertEqual derniere(m), "go depth 8"
  u\chercher_profondeur 14
  helpers.assertEqual derniere(m), "go depth 14"
  u\chercher_profondeur!
  helpers.assertEqual derniere(m), "go movetime 1000", "sans profondeur : movetime par défaut"
  helpers.assertEqual u.movetime, 1000, "chercher_profondeur ne change pas movetime"

push helpers.runTest "infos! : dernière info de chaque multipv (cp + pv)", ->
  m = FauxMoteur.nouveau!
  u = Uci.nouveau m
  u\demarrer!
  u\position {"e2e4", "e7e5"}
  u\chercher_profondeur 10
  for l in *{INFO_1, INFO_2, "bestmove b1c3 ponder g8f6"}
    m\pousser l
  helpers.assertEqual u\sonder!, "b1c3"
  i = u\infos!
  helpers.assertEqual i[1].cp, 123
  helpers.assertEqual i[1].pv[1], "b1c3"
  helpers.assertEqual #i[1].pv, 7, "pv complet"
  helpers.assertEqual i[2].cp, 112
  helpers.assertEqual i[2].pv[1], "g1f3"
  helpers.assertEqual i[3], nil, "aucun multipv 3 demandé"

push helpers.runTest "infos! : la dernière ligne d'un multipv remplace la précédente", ->
  m = FauxMoteur.nouveau!
  u = Uci.nouveau m
  u\demarrer!
  u\position {"e2e4", "e7e5"}
  u\chercher_profondeur 8
  m\pousser "info depth 8 seldepth 11 multipv 1 score cp 86 nodes 15487 nps 1 tbhits 0 time 22 pv g1f3 b8c6"
  m\pousser "info depth 9 seldepth 12 multipv 1 score cp 78 nodes 23514 nps 1 tbhits 0 time 31 pv b1c3 b8c6 g1f3"
  m\pousser "bestmove b1c3 ponder b8c6"
  helpers.assertEqual u\sonder!, "b1c3"
  i = u\infos!
  helpers.assertEqual i[1].cp, 78, "la profondeur 9 écrase la 8"
  helpers.assertEqual i[1].pv[1], "b1c3"

push helpers.runTest "infos! : ligne sans multipv = multipv 1", ->
  m = FauxMoteur.nouveau!
  u = Uci.nouveau m
  u\demarrer!
  u\position {"e2e4", "e7e5"}
  u\chercher_profondeur 8
  m\pousser INFO_SANS_MULTIPV
  m\pousser "bestmove g1f3 ponder b8c6"
  helpers.assertEqual u\sonder!, "g1f3"
  i = u\infos!
  helpers.assertEqual i[1].cp, 86
  helpers.assertEqual i[1].pv[1], "g1f3"
  helpers.assertEqual i[2], nil

push helpers.runTest "infos! : scores de mat (positif et négatif)", ->
  m = FauxMoteur.nouveau!
  u = Uci.nouveau m
  u\demarrer!
  u\position {"e2e4"}
  u\chercher_profondeur 12
  m\pousser "info depth 12 seldepth 3 multipv 1 score mate -1 nodes 30 nps 1 tbhits 0 time 0 pv g8h8 f7g7"
  m\pousser "info depth 8 seldepth 12 multipv 1 score mate 3 nodes 1489 nps 1 tbhits 0 time 2 pv a1a8 h7h5"
  m\pousser "bestmove a1a8 ponder h7h5"
  u\sonder!
  helpers.assertEqual u\infos![1].mat, 3, "mate 3 (le mat remplace le cp du multipv 1)"
  helpers.assertEqual u\infos![1].cp, nil, "pas de cp concurrent"
  helpers.assertEqual u\infos![1].pv[1], "a1a8"

push helpers.runTest "fin! : mat (score mate 0) puis bestmove (none)", ->
  m = FauxMoteur.nouveau {meilleur_coup: "(none)"}
  u = Uci.nouveau m
  u\demarrer!
  u\position {"f2f3", "e7e5", "g2g4", "d8h4"}
  u\chercher_profondeur 8
  m\pousser "info depth 0 score mate 0"
  m\pousser "bestmove (none)"
  helpers.assertEqual u\sonder!, nil, "bestmove (none) : aucun coup"
  helpers.assertEqual u\fin!, "mate", "mat détecté"
  helpers.assertEqual u\infos![1].mat, 0

push helpers.runTest "fin! : pat (score cp 0) puis bestmove (none)", ->
  m = FauxMoteur.nouveau {meilleur_coup: "(none)"}
  u = Uci.nouveau m
  u\demarrer!
  u\position {}, "7k/5Q2/6K1/8/8/8/8/8 b - - 0 1"
  u\chercher_profondeur 8
  m\pousser "info depth 0 score cp 0"
  m\pousser "bestmove (none)"
  helpers.assertEqual u\sonder!, nil
  helpers.assertEqual u\fin!, "pat", "pat détecté"

push helpers.runTest "fin! : position normale -> nil, et remis à nil au coup suivant", ->
  m = FauxMoteur.nouveau!
  u = Uci.nouveau m
  u\demarrer!
  u\position {"e2e4"}
  u\chercher_profondeur 10
  helpers.assertEqual u\fin!, nil, "aucune recherche terminée : nil"
  m\pousser INFO_1
  m\pousser "bestmove b1c3 ponder g8f6"
  helpers.assertEqual u\sonder!, "b1c3"
  helpers.assertEqual u\fin!, nil, "position normale : fin nil"
  helpers.assertEqual #u\infos!, 1, "les infos de la recherche précédente sont conservées"
  u\position {"d2d4"}
  helpers.assertEqual #u\infos!, 0, "position : remise à zéro des infos"
  helpers.assertEqual u\fin!, nil

push helpers.runTest "lignes parasites (info string, options) : ignorées sans erreur", ->
  m = FauxMoteur.nouveau!
  u = Uci.nouveau m
  u\demarrer!
  u\position {"e2e4"}
  u\chercher_profondeur 8
  m\pousser "id name Stockfish 11"
  m\pousser "info string NNUE evaluation using nn-62ef826d1a6d.nnue enabled"
  m\pousser "option name MultiPV type spin default 1 min 1 max 500"
  m\pousser "info depth 1 score cp 0 nodes 1 pv e2e4"
  m\pousser "bestmove e2e4 ponder e7e5"
  helpers.assertEqual u\sonder!, "e2e4"
  helpers.assertEqual u\infos![1].pv[1], "e2e4", "la seule ligne info utile est retenue"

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

push helpers.runTest "emplacements! : binaire embarqué puis stockfish du PATH, rien de hérité", ->
  liste = Uci.emplacements!
  helpers.assertEqual type(liste), "table", "emplacements! doit renvoyer une liste"
  helpers.assertEqual liste[#liste], "stockfish", "stockfish du PATH en dernier"
  for e in *liste
    helpers.assertFalse (e\match "resources/bin") != nil, "emplacement kochess retiré : #{e}"
    helpers.assertFalse (e\match "koreader/stockfish") != nil, "emplacement koreader retiré : #{e}"
    helpers.assertFalse (e\match "/bin/stockfish$") != nil, "installation manuelle bin/stockfish retirée : #{e}"

push helpers.runTest "un seul transport : plus de constructeur parallèle pour la .so", ->
  helpers.assertEqual Uci.transport_bibliotheque, nil, "transport_bibliotheque supprimé"
  helpers.assertEqual type(Uci.action_fils), "function", "action_fils prépare le fils avant le fork"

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

push helpers.runTest "localiser_binaire! : ignore les emplacements hérités, accepte stockfish du PATH", ->
  base = dossier_temporaire!
  ecrire_binaire "#{base}/resources/bin/stockfish", moteur_factice
  ecrire_binaire "#{base}/koreader/stockfish", moteur_factice
  ecrire_binaire "#{base}/bin/stockfish", moteur_factice
  ecrire_binaire "#{base}/stockfish", moteur_factice
  avec_repertoire base, ->
    helpers.assertEqual Uci.localiser_binaire!, "stockfish", "seul stockfish du PATH est accepté"

push helpers.runTest "cible : une seule table machine -> cible Linux/Android", ->
  -- Plus deux familles de fonctions paralleles : une seule table, un seul
  -- repli ffi, un seul chemin de detection pour les deux plateformes.
  helpers.assertEqual Uci.cible_machine.x86_64.linux, "x86_64"
  helpers.assertEqual Uci.cible_machine.x86_64.android, "x86_64"
  helpers.assertEqual Uci.cible_machine.aarch64.linux, "aarch64"
  helpers.assertEqual Uci.cible_machine.aarch64.android, "arm64-v8a"
  helpers.assertEqual Uci.cible_machine.armv7l.linux, "armv7"
  helpers.assertEqual Uci.cible_machine.armv7l.android, "armeabi-v7a"
  helpers.assertEqual Uci.cible_machine.i686.linux, "i686"
  helpers.assertEqual Uci.cible_machine.i686.android, "x86"
  helpers.assertEqual Uci.cible_machine.armv6l, nil, "pas de binaire ARMv6"
  helpers.assertEqual Uci.cible_machine.mips, nil
  helpers.assertEqual Uci.cible_ffi.x64.linux, "x86_64"
  helpers.assertEqual Uci.cible_ffi.x86.linux, "i686"
  helpers.assertEqual Uci.cible_ffi.arm64.android, "arm64-v8a"
  helpers.assertEqual Uci.cible_ffi.arm.linux, "armv7"
  helpers.assertEqual Uci.cible_ffi.ppc, nil
  helpers.assertEqual Uci.abi_depuis_machine, nil, "detection Android unifiee"
  helpers.assertEqual Uci.arch_depuis_machine, nil, "detection Linux unifiee"

push helpers.runTest "Linux : bin/linux-<arch>/stockfish en tete, repli sur stockfish", ->
  ancien_est, ancienne_machine = Uci.est_android, Uci.machine
  ok, err = pcall ->
    Uci.est_android = -> false
    Uci.machine = -> "x86_64"
    base = dossier_temporaire!
    ecrire_binaire "#{base}/bin/linux-x86_64/stockfish", moteur_factice
    ecrire_binaire "#{base}/stockfish", moteur_factice
    avec_repertoire base, ->
      cible = Uci.cible!
      helpers.assertEqual cible.plateforme, "linux"
      helpers.assertEqual cible.nom, "x86_64"
      attendu, bibliotheque = Uci.binaire_embarque!
      helpers.assertFalse bibliotheque, "un executable, pas une bibliotheque"
      helpers.assertTrue attendu and attendu\match("bin/linux%-x86_64/stockfish$") != nil,
        "emplacement attendu : #{tostring attendu}"
      helpers.assertEqual Uci.candidats![1], attendu, "le binaire du plugin passe avant stockfish du PATH"
      helpers.assertEqual Uci.localiser_binaire!, attendu
      os.remove attendu
      helpers.assertEqual Uci.localiser_binaire!, "stockfish", "sans binaire pour l'arch, repli sur stockfish"
  Uci.est_android, Uci.machine = ancien_est, ancienne_machine
  error err unless ok

push helpers.runTest "macOS : aucun binaire embarque, repli sur le PATH", ->
  ancien_linux = Uci.est_linux
  ok, err = pcall ->
    Uci.est_linux = -> false
    helpers.assertEqual Uci.cible!, nil
    helpers.assertEqual Uci.binaire_embarque!, nil
    for c in *Uci.candidats!
      helpers.assertFalse c\match("bin/linux%-") != nil, "candidat Linux sur macOS : #{c}"
  Uci.est_linux = ancien_linux
  error err unless ok

push helpers.runTest "Android : .so du plugin sans bit executable, jamais nativeLibraryDir", ->
  ancien_android = package.loaded["android"]
  ancien_est, ancien_abi = Uci.est_android, Uci.abi_android
  ok, err = pcall ->
    package.loaded["android"] = {nativeLibraryDir: "/data/app/lib"}
    Uci.est_android = -> true
    Uci.abi_android = -> "arm64-v8a"
    avec_repertoire dossier_temporaire!, ->
      cible = Uci.cible!
      helpers.assertEqual cible.plateforme, "android"
      helpers.assertEqual cible.nom, "arm64-v8a"
      lib, bibliotheque = Uci.binaire_embarque!
      helpers.assertTrue bibliotheque, "une bibliotheque .so, pas un executable"
      helpers.assertTrue lib and lib\match("bin/android%-arm64%-v8a/libstockfish%.so$"),
        "emplacement attendu : #{tostring lib}"
      ecrire_binaire lib, "bibliotheque factice", false
      liste = Uci.candidats!
      helpers.assertEqual liste[1], lib, "la .so du plugin est en tete"
      for c in *liste
        helpers.assertFalse c == "/data/app/lib/libstockfish.so",
          "aucun candidat nativeLibraryDir : #{c}"
      helpers.assertEqual Uci.localiser_binaire!, lib,
        "un .so non executable doit etre accepte (dlopen, pas execve)"
  package.loaded["android"] = ancien_android
  Uci.est_android, Uci.abi_android = ancien_est, ancien_abi
  error err unless ok

push helpers.runTest "bibliotheque_privee : copie le .so dans le dossier de l'app, une seule fois", ->
  ancien_android = package.loaded["android"]
  ancien_est = Uci.est_android
  base = dossier_temporaire!
  prive = "#{base}/app-files"
  source = "#{base}/plugin/libstockfish.so"
  os.execute "mkdir -p '#{prive}'"
  ecrire_binaire source, "contenu du moteur", false
  ok, err = pcall ->
    package.loaded["android"] = {dir: prive}
    Uci.est_android = -> true
    dest = Uci.bibliotheque_privee source
    helpers.assertEqual dest, "#{prive}/libstockfish.so"
    f = io.open dest, "rb"
    helpers.assertTrue f != nil, "la copie doit exister"
    helpers.assertEqual f\read("*a"), "contenu du moteur"
    f\close!
    ecrire_binaire source, "XXXXXXXXXXXXXXXXX", false
    Uci.bibliotheque_privee source
    f = io.open dest, "rb"
    helpers.assertEqual f\read("*a"), "contenu du moteur", "copie reutilisee si taille identique"
    f\close!
  package.loaded["android"] = ancien_android
  Uci.est_android = ancien_est
  error err unless ok

push helpers.runTest "mort! : detecte un fils tue, le reap, et fermer! reste sur", ->
  chemin = trouver_chemin "cat"
  unless chemin
    print "(cat introuvable : test sauté)"
    return
  t, err = Uci.transport_processus chemin
  helpers.assertTrue type(t) == "table", "transport_processus a echoué : #{tostring err}"
  ffi.C.kill t.pid, 9
  mort = false
  essais = 0
  while not mort and essais < 500
    mort = t\mort!
    pcall -> ffi.C.usleep 10000
    essais += 1
  helpers.assertTrue mort, "mort! doit voir le fils tue"
  helpers.assertEqual t.pid, nil, "le fils doit etre reapé"
  t\fermer!
  helpers.assertTrue t.ferme

os.exit 1 if not helpers.report results
print "All tests passed"
