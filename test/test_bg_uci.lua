local helpers = require("test.helpers")
local Uci = require("bg_uci")
local FauxMoteur = require("test.faux_moteur")
local ffi = require("ffi")
local lfs = require("lfs")
local results = { }
local push
push = function(v)
  results[#results + 1] = v
end
local derniere
derniere = function(m)
  return m.envoyees[#m.envoyees]
end
local moteur_factice = [[#!/bin/sh
while read ligne; do
  case "$ligne" in
    uci) echo "id name Faux Moteur"; echo "uciok" ;;
    isready) echo "readyok" ;;
    go*) echo "bestmove e2e4" ;;
    quit) exit 0 ;;
  esac
done
]]
local dossier_temporaire
dossier_temporaire = function()
  local base = "/tmp/test_bg_uci_" .. tostring(os.time()) .. "_" .. tostring(math.random(1, 1000000))
  os.execute("mkdir -p '" .. tostring(base) .. "'")
  return base
end
local ecrire_binaire
ecrire_binaire = function(chemin, contenu, executable)
  if executable == nil then
    executable = true
  end
  local parent = chemin:match("^(.*)/[^/]+$")
  if parent then
    os.execute("mkdir -p '" .. tostring(parent) .. "'")
  end
  local f = io.open(chemin, "w")
  f:write(contenu)
  f:close()
  return os.execute("chmod " .. tostring(executable and "755" or "644") .. " '" .. tostring(chemin) .. "'")
end
local avec_repertoire
avec_repertoire = function(base, fn)
  local ancien = lfs.currentdir()
  lfs.chdir(base)
  local ok, err = pcall(fn)
  lfs.chdir(ancien)
  if not (ok) then
    return error(err)
  end
end
local trouver_chemin
trouver_chemin = function(nom)
  local chemin_path = os.getenv("PATH") or ""
  for rep in chemin_path:gmatch("[^:]+") do
    local p = tostring(rep) .. "/" .. tostring(nom)
    local f = io.open(p, "rb")
    if f then
      f:close()
      return p
    end
  end
  return nil
end
push(helpers.runTest("poignée de main : uci puis uciok et readyok", function()
  local m = FauxMoteur.nouveau()
  local u = Uci.nouveau(m)
  helpers.assertTrue(u:demarrer(), "demarrer! doit renvoyer vrai")
  helpers.assertTrue(u.uciok, "uciok doit être posé")
  helpers.assertTrue(u.readyok, "readyok doit être posé")
  helpers.assertEqual(m.envoyees[1], "uci")
  return helpers.assertEqual(m.envoyees[2], "isready")
end))
push(helpers.runTest("niveau 1 : Skill Level 0, movetime 100", function()
  local m = FauxMoteur.nouveau()
  local u = Uci.nouveau(m)
  u:demarrer()
  u:niveau(1)
  helpers.assertEqual(derniere(m), "setoption name Skill Level value 0")
  u:chercher()
  return helpers.assertEqual(derniere(m), "go movetime 100")
end))
push(helpers.runTest("niveau 5 : Skill Level 8 (plancher du calcul), movetime 500", function()
  local m = FauxMoteur.nouveau()
  local u = Uci.nouveau(m)
  u:demarrer()
  u:niveau(5)
  helpers.assertEqual(derniere(m), "setoption name Skill Level value 8")
  u:chercher()
  return helpers.assertEqual(derniere(m), "go movetime 500")
end))
push(helpers.runTest("niveau 10 : Skill Level 20, movetime 1000", function()
  local m = FauxMoteur.nouveau()
  local u = Uci.nouveau(m)
  u:demarrer()
  u:niveau(10)
  helpers.assertEqual(derniere(m), "setoption name Skill Level value 20")
  u:chercher()
  return helpers.assertEqual(derniere(m), "go movetime 1000")
end))
push(helpers.runTest("niveau Elo 1800 : UCI_LimitStrength true puis UCI_Elo 1800 (aucun Skill Level)", function()
  local m = FauxMoteur.nouveau()
  local u = Uci.nouveau(m)
  u:demarrer()
  helpers.assertEqual(u:niveau(1800), 1800, "renvoie l'Elo appliqué")
  helpers.assertEqual(m.envoyees[#m.envoyees - 1], "setoption name UCI_LimitStrength value true")
  helpers.assertEqual(m.envoyees[#m.envoyees], "setoption name UCI_Elo value 1800")
  local _list_0 = m.envoyees
  for _index_0 = 1, #_list_0 do
    local l = _list_0[_index_0]
    helpers.assertFalse(l:match("Skill Level") ~= nil, "aucun Skill Level en mode Elo : " .. tostring(l))
  end
  helpers.assertEqual(u.skill, nil, "champ skill remis à nil")
  u:chercher()
  return helpers.assertEqual(derniere(m), "go movetime 370", "movetime linéaire 1350->100 ms … 2850->1000 ms")
end))
push(helpers.runTest("niveau Elo hors plage : 100 -> 1350, 3000 -> 2850", function()
  local m = FauxMoteur.nouveau()
  local u = Uci.nouveau(m)
  u:demarrer()
  helpers.assertEqual(u:niveau(100), 1350)
  helpers.assertEqual(m.envoyees[#m.envoyees], "setoption name UCI_Elo value 1350")
  helpers.assertEqual(u.movetime, 100)
  m = FauxMoteur.nouveau()
  u = Uci.nouveau(m)
  u:demarrer()
  helpers.assertEqual(u:niveau(3000), 2850)
  helpers.assertEqual(m.envoyees[#m.envoyees], "setoption name UCI_Elo value 2850")
  return helpers.assertEqual(u.movetime, 1000)
end))
push(helpers.runTest("niveau Elo puis 1..10 : retour au Skill Level, limite de force levée", function()
  local m = FauxMoteur.nouveau()
  local u = Uci.nouveau(m)
  u:demarrer()
  u:niveau(1800)
  u:niveau(5)
  helpers.assertEqual(m.envoyees[#m.envoyees - 1], "setoption name UCI_LimitStrength value false")
  helpers.assertEqual(m.envoyees[#m.envoyees], "setoption name Skill Level value 8", "puis le Skill Level (niveau 5)")
  helpers.assertEqual(u.elo, nil, "champ elo remis à nil")
  u:chercher()
  helpers.assertEqual(derniere(m), "go movetime 500")
  local _list_0
  do
    local _tbl_0 = { }
    for i = #m.envoyees - 2, #m.envoyees do
      local _key_0, _val_0 = m.envoyees[i]
      _tbl_0[_key_0] = _val_0
    end
    _list_0 = _tbl_0
  end
  for _index_0 = 1, #_list_0 do
    local l = _list_0[_index_0]
    helpers.assertFalse(l:match("UCI_Elo") ~= nil, "aucun UCI_Elo au retour en 1..10 : " .. tostring(l))
  end
end))
push(helpers.runTest("niveau 1..10 seul : Skill Level, aucun UCI_Elo (limite de force levée)", function()
  local m = FauxMoteur.nouveau()
  local u = Uci.nouveau(m)
  u:demarrer()
  u:niveau(7)
  helpers.assertEqual(m.envoyees[#m.envoyees - 1], "setoption name UCI_LimitStrength value false")
  helpers.assertEqual(derniere(m), "setoption name Skill Level value 13")
  local _list_0 = m.envoyees
  for _index_0 = 1, #_list_0 do
    local l = _list_0[_index_0]
    helpers.assertFalse(l:match("UCI_Elo") ~= nil, "aucun UCI_Elo en mode Skill Level : " .. tostring(l))
  end
end))
push(helpers.runTest("position startpos avec les coups", function()
  local m = FauxMoteur.nouveau()
  local u = Uci.nouveau(m)
  u:position({
    "e2e4",
    "e7e5"
  })
  return helpers.assertEqual(derniere(m), "position startpos moves e2e4 e7e5")
end))
push(helpers.runTest("position startpos seule (aucun coup)", function()
  local m = FauxMoteur.nouveau()
  local u = Uci.nouveau(m)
  u:position({ })
  helpers.assertEqual(derniere(m), "position startpos")
  u:position()
  return helpers.assertEqual(derniere(m), "position startpos")
end))
push(helpers.runTest("position fen avec coups", function()
  local m = FauxMoteur.nouveau()
  local u = Uci.nouveau(m)
  local fen = "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1"
  u:position({
    "e2e4"
  }, fen)
  return helpers.assertEqual(derniere(m), "position fen " .. tostring(fen) .. " moves e2e4")
end))
push(helpers.runTest("sonder! : nil tant que bestmove absent, puis e2e4", function()
  local m = FauxMoteur.nouveau()
  local u = Uci.nouveau(m)
  u:demarrer()
  helpers.assertEqual(u:sonder(), nil, "aucun bestmove avant go")
  u:position({
    "e2e4"
  })
  helpers.assertEqual(u:sonder(), nil)
  u:chercher()
  helpers.assertEqual(u:sonder(), "e2e4")
  return helpers.assertEqual(u:sonder(), nil, "bestmove consommé : second appel à nil")
end))
push(helpers.runTest("bestmove (none) : renvoie nil sans erreur", function()
  local m = FauxMoteur.nouveau({
    meilleur_coup = "(none)"
  })
  local u = Uci.nouveau(m)
  u:demarrer()
  u:chercher()
  return helpers.assertEqual(u:sonder(), nil)
end))
push(helpers.runTest("chercher! écarte un bestmove antérieur non consommé", function()
  local m = FauxMoteur.nouveau({
    ignorer_go = true
  })
  local u = Uci.nouveau(m)
  u:demarrer()
  m:pousser("bestmove z9z9")
  u:chercher()
  return helpers.assertEqual(u:sonder(), nil, "le bestmove obsolète ne doit pas être rendu")
end))
push(helpers.runTest("lignes coupées ou inconnues : ignorées sans erreur", function()
  local m = FauxMoteur.nouveau()
  local u = Uci.nouveau(m)
  u:demarrer()
  m:pousser("bestmo")
  m:pousser("bestmove")
  m:pousser("bestmove ")
  m:pousser("id name")
  m:pousser("option name Foo type spin default")
  m:pousser("")
  m:pousser("     ")
  helpers.assertEqual(u:sonder(), nil, "aucun coup tant que bestmove est incomplet")
  m:pousser("bestmove d7d5 ponder g8f6")
  return helpers.assertEqual(u:sonder(), "d7d5")
end))
push(helpers.runTest("arreter! : envoie quit puis ferme (idempotent)", function()
  local m = FauxMoteur.nouveau()
  local u = Uci.nouveau(m)
  u:demarrer()
  u:arreter()
  helpers.assertEqual(derniere(m), "quit")
  helpers.assertTrue(m.ferme, "le transport doit être fermé")
  helpers.assertEqual(#m.envoyees, 3, "uci, isready, quit")
  helpers.assertEqual(u:sonder(), nil, "sonder! après fermeture ne doit pas planter")
  u:arreter()
  return helpers.assertEqual(#m.envoyees, 3, "arreter! deux fois = un seul quit")
end))
local INFO_1 = "info depth 10 seldepth 14 multipv 1 score cp 123 nodes 35404 nps 823348 tbhits 0 time 43 pv b1c3 g8f6 g1f3 d8e7 d2d3 b8c6 f1e2"
local INFO_2 = "info depth 10 seldepth 15 multipv 2 score cp 112 nodes 35404 nps 823348 tbhits 0 time 43 pv g1f3 g8f6 b1c3 d8e7 f1e2 c7c6 d2d4 d7d5 e4d5"
local INFO_SANS_MULTIPV = "info depth 8 seldepth 11 score cp 86 nodes 15487 nps 703954 tbhits 0 time 22 pv g1f3 b8c6 d2d4 e5d4"
push(helpers.runTest("multipv : envoie setoption MultiPV et garde la valeur", function()
  local m = FauxMoteur.nouveau()
  local u = Uci.nouveau(m)
  u:demarrer()
  helpers.assertEqual(u.nb_multipv, 1, "MultiPV vaut 1 par défaut")
  u:multipv(2)
  helpers.assertEqual(derniere(m), "setoption name MultiPV value 2")
  helpers.assertEqual(u.nb_multipv, 2, "valeur mémorisée")
  u:multipv(3)
  return helpers.assertEqual(derniere(m), "setoption name MultiPV value 3")
end))
push(helpers.runTest("chercher_profondeur : go depth d, sans toucher a chercher", function()
  local m = FauxMoteur.nouveau()
  local u = Uci.nouveau(m)
  u:demarrer()
  u:chercher_profondeur(8)
  helpers.assertEqual(derniere(m), "go depth 8")
  u:chercher_profondeur(14)
  helpers.assertEqual(derniere(m), "go depth 14")
  u:chercher_profondeur()
  helpers.assertEqual(derniere(m), "go movetime 1000", "sans profondeur : movetime par défaut")
  return helpers.assertEqual(u.movetime, 1000, "chercher_profondeur ne change pas movetime")
end))
push(helpers.runTest("infos! : dernière info de chaque multipv (cp + pv)", function()
  local m = FauxMoteur.nouveau()
  local u = Uci.nouveau(m)
  u:demarrer()
  u:position({
    "e2e4",
    "e7e5"
  })
  u:chercher_profondeur(10)
  local _list_0 = {
    INFO_1,
    INFO_2,
    "bestmove b1c3 ponder g8f6"
  }
  for _index_0 = 1, #_list_0 do
    local l = _list_0[_index_0]
    m:pousser(l)
  end
  helpers.assertEqual(u:sonder(), "b1c3")
  local i = u:infos()
  helpers.assertEqual(i[1].cp, 123)
  helpers.assertEqual(i[1].pv[1], "b1c3")
  helpers.assertEqual(#i[1].pv, 7, "pv complet")
  helpers.assertEqual(i[2].cp, 112)
  helpers.assertEqual(i[2].pv[1], "g1f3")
  return helpers.assertEqual(i[3], nil, "aucun multipv 3 demandé")
end))
push(helpers.runTest("infos! : la dernière ligne d'un multipv remplace la précédente", function()
  local m = FauxMoteur.nouveau()
  local u = Uci.nouveau(m)
  u:demarrer()
  u:position({
    "e2e4",
    "e7e5"
  })
  u:chercher_profondeur(8)
  m:pousser("info depth 8 seldepth 11 multipv 1 score cp 86 nodes 15487 nps 1 tbhits 0 time 22 pv g1f3 b8c6")
  m:pousser("info depth 9 seldepth 12 multipv 1 score cp 78 nodes 23514 nps 1 tbhits 0 time 31 pv b1c3 b8c6 g1f3")
  m:pousser("bestmove b1c3 ponder b8c6")
  helpers.assertEqual(u:sonder(), "b1c3")
  local i = u:infos()
  helpers.assertEqual(i[1].cp, 78, "la profondeur 9 écrase la 8")
  return helpers.assertEqual(i[1].pv[1], "b1c3")
end))
push(helpers.runTest("infos! : ligne sans multipv = multipv 1", function()
  local m = FauxMoteur.nouveau()
  local u = Uci.nouveau(m)
  u:demarrer()
  u:position({
    "e2e4",
    "e7e5"
  })
  u:chercher_profondeur(8)
  m:pousser(INFO_SANS_MULTIPV)
  m:pousser("bestmove g1f3 ponder b8c6")
  helpers.assertEqual(u:sonder(), "g1f3")
  local i = u:infos()
  helpers.assertEqual(i[1].cp, 86)
  helpers.assertEqual(i[1].pv[1], "g1f3")
  return helpers.assertEqual(i[2], nil)
end))
push(helpers.runTest("infos! : scores de mat (positif et négatif)", function()
  local m = FauxMoteur.nouveau()
  local u = Uci.nouveau(m)
  u:demarrer()
  u:position({
    "e2e4"
  })
  u:chercher_profondeur(12)
  m:pousser("info depth 12 seldepth 3 multipv 1 score mate -1 nodes 30 nps 1 tbhits 0 time 0 pv g8h8 f7g7")
  m:pousser("info depth 8 seldepth 12 multipv 1 score mate 3 nodes 1489 nps 1 tbhits 0 time 2 pv a1a8 h7h5")
  m:pousser("bestmove a1a8 ponder h7h5")
  u:sonder()
  helpers.assertEqual(u:infos()[1].mat, 3, "mate 3 (le mat remplace le cp du multipv 1)")
  helpers.assertEqual(u:infos()[1].cp, nil, "pas de cp concurrent")
  return helpers.assertEqual(u:infos()[1].pv[1], "a1a8")
end))
push(helpers.runTest("fin! : mat (score mate 0) puis bestmove (none)", function()
  local m = FauxMoteur.nouveau({
    meilleur_coup = "(none)"
  })
  local u = Uci.nouveau(m)
  u:demarrer()
  u:position({
    "f2f3",
    "e7e5",
    "g2g4",
    "d8h4"
  })
  u:chercher_profondeur(8)
  m:pousser("info depth 0 score mate 0")
  m:pousser("bestmove (none)")
  helpers.assertEqual(u:sonder(), nil, "bestmove (none) : aucun coup")
  helpers.assertEqual(u:fin(), "mate", "mat détecté")
  return helpers.assertEqual(u:infos()[1].mat, 0)
end))
push(helpers.runTest("fin! : pat (score cp 0) puis bestmove (none)", function()
  local m = FauxMoteur.nouveau({
    meilleur_coup = "(none)"
  })
  local u = Uci.nouveau(m)
  u:demarrer()
  u:position({ }, "7k/5Q2/6K1/8/8/8/8/8 b - - 0 1")
  u:chercher_profondeur(8)
  m:pousser("info depth 0 score cp 0")
  m:pousser("bestmove (none)")
  helpers.assertEqual(u:sonder(), nil)
  return helpers.assertEqual(u:fin(), "pat", "pat détecté")
end))
push(helpers.runTest("fin! : position normale -> nil, et remis à nil au coup suivant", function()
  local m = FauxMoteur.nouveau()
  local u = Uci.nouveau(m)
  u:demarrer()
  u:position({
    "e2e4"
  })
  u:chercher_profondeur(10)
  helpers.assertEqual(u:fin(), nil, "aucune recherche terminée : nil")
  m:pousser(INFO_1)
  m:pousser("bestmove b1c3 ponder g8f6")
  helpers.assertEqual(u:sonder(), "b1c3")
  helpers.assertEqual(u:fin(), nil, "position normale : fin nil")
  helpers.assertEqual(#u:infos(), 1, "les infos de la recherche précédente sont conservées")
  u:position({
    "d2d4"
  })
  helpers.assertEqual(#u:infos(), 0, "position : remise à zéro des infos")
  return helpers.assertEqual(u:fin(), nil)
end))
push(helpers.runTest("lignes parasites (info string, options) : ignorées sans erreur", function()
  local m = FauxMoteur.nouveau()
  local u = Uci.nouveau(m)
  u:demarrer()
  u:position({
    "e2e4"
  })
  u:chercher_profondeur(8)
  m:pousser("id name Stockfish 11")
  m:pousser("info string NNUE evaluation using nn-62ef826d1a6d.nnue enabled")
  m:pousser("option name MultiPV type spin default 1 min 1 max 500")
  m:pousser("info depth 1 score cp 0 nodes 1 pv e2e4")
  m:pousser("bestmove e2e4 ponder e7e5")
  helpers.assertEqual(u:sonder(), "e2e4")
  return helpers.assertEqual(u:infos()[1].pv[1], "e2e4", "la seule ligne info utile est retenue")
end))
push(helpers.runTest("localiser_binaire : un chemin ou nil, sans erreur", function()
  local b = Uci.localiser_binaire()
  return helpers.assertTrue(b == nil or type(b) == "string", "attendu chemin ou nil, obtenu " .. tostring(type(b)))
end))
push(helpers.runTest("transport réel : fork/exec/pipe non bloquant (cat)", function()
  local chemin = trouver_chemin("cat")
  if not (chemin) then
    print("(cat introuvable : test sauté)")
    return 
  end
  local t, err = Uci.transport_processus(chemin)
  helpers.assertTrue(type(t) == "table", "transport_processus a échoué : " .. tostring(tostring(err)))
  t:ecrire("uci")
  local lignes = { }
  local essais = 0
  while #lignes == 0 and essais < 500 do
    local _list_0 = t:lire()
    for _index_0 = 1, #_list_0 do
      local l = _list_0[_index_0]
      lignes[#lignes + 1] = l
    end
    essais = essais + 1
    if #lignes == 0 then
      pcall(function()
        return ffi.C.usleep(10000)
      end)
    end
  end
  helpers.assertEqual(lignes[1], "uci", "cat doit renvoyer la ligne écrite")
  local reste = t:lire()
  helpers.assertEqual(#reste, 0, "aucune autre ligne attendue")
  t:fermer()
  helpers.assertTrue(t.ferme)
  helpers.assertEqual(t.pid, nil, "le fils doit être réapé (pas d'orphelin)")
  local apres = t:lire()
  return helpers.assertEqual(#apres, 0, "lire! après fermer! renvoie {}")
end))
push(helpers.runTest("emplacements! : binaire embarqué puis stockfish du PATH, rien de hérité", function()
  local liste = Uci.emplacements()
  helpers.assertEqual(type(liste), "table", "emplacements! doit renvoyer une liste")
  helpers.assertEqual(liste[#liste], "stockfish", "stockfish du PATH en dernier")
  for _index_0 = 1, #liste do
    local e = liste[_index_0]
    helpers.assertFalse((e:match("resources/bin")) ~= nil, "emplacement kochess retiré : " .. tostring(e))
    helpers.assertFalse((e:match("koreader/stockfish")) ~= nil, "emplacement koreader retiré : " .. tostring(e))
    helpers.assertFalse((e:match("/bin/stockfish$")) ~= nil, "installation manuelle bin/stockfish retirée : " .. tostring(e))
  end
end))
push(helpers.runTest("un seul transport : plus de constructeur parallèle pour la .so", function()
  helpers.assertEqual(Uci.transport_bibliotheque, nil, "transport_bibliotheque supprimé")
  return helpers.assertEqual(type(Uci.action_fils), "function", "action_fils prépare le fils avant le fork")
end))
push(helpers.runTest("localiser_binaire! : nom relatif sans / puis transport réel (défaut 1)", function()
  local base = dossier_temporaire()
  ecrire_binaire(tostring(base) .. "/stockfish", moteur_factice)
  return avec_repertoire(base, function()
    local c = Uci.localiser_binaire()
    helpers.assertEqual(c, "stockfish", "candidat relatif sans / attendu")
    local t, err = Uci.transport_processus(c)
    helpers.assertTrue(type(t) == "table", "transport_processus a échoué : " .. tostring(tostring(err)))
    local u = Uci.nouveau(t)
    local demarre, derr = u:demarrer()
    helpers.assertTrue(demarre, "démarrage du moteur : " .. tostring(tostring(derr)))
    u:position({
      "e2e4"
    })
    u:chercher()
    local coup = nil
    local essais = 0
    while coup == nil and essais < 1000 do
      coup = u:sonder()
      pcall(function()
        return ffi.C.usleep(10000)
      end)
      essais = essais + 1
    end
    helpers.assertEqual(coup, "e2e4", "bestmove attendu du moteur réel")
    u:arreter()
    return helpers.assertTrue(t.ferme, "transport fermé")
  end)
end))
push(helpers.runTest("localiser_binaire! : candidat non exécutable ignoré", function()
  local base = dossier_temporaire()
  ecrire_binaire(tostring(base) .. "/stockfish", moteur_factice, false)
  return avec_repertoire(base, function()
    return helpers.assertEqual(Uci.localiser_binaire(), nil, "un fichier non exécutable doit être sauté")
  end)
end))
push(helpers.runTest("localiser_binaire! : ignore les emplacements hérités, accepte stockfish du PATH", function()
  local base = dossier_temporaire()
  ecrire_binaire(tostring(base) .. "/resources/bin/stockfish", moteur_factice)
  ecrire_binaire(tostring(base) .. "/koreader/stockfish", moteur_factice)
  ecrire_binaire(tostring(base) .. "/bin/stockfish", moteur_factice)
  ecrire_binaire(tostring(base) .. "/stockfish", moteur_factice)
  return avec_repertoire(base, function()
    return helpers.assertEqual(Uci.localiser_binaire(), "stockfish", "seul stockfish du PATH est accepté")
  end)
end))
push(helpers.runTest("cible : une seule table machine -> cible Linux/Android", function()
  helpers.assertEqual(Uci.cible_machine.x86_64.linux, "x86_64")
  helpers.assertEqual(Uci.cible_machine.x86_64.android, "x86_64")
  helpers.assertEqual(Uci.cible_machine.aarch64.linux, "aarch64")
  helpers.assertEqual(Uci.cible_machine.aarch64.android, "arm64-v8a")
  helpers.assertEqual(Uci.cible_machine.armv7l.linux, "armv7")
  helpers.assertEqual(Uci.cible_machine.armv7l.android, "armeabi-v7a")
  helpers.assertEqual(Uci.cible_machine.i686.linux, "i686")
  helpers.assertEqual(Uci.cible_machine.i686.android, "x86")
  helpers.assertEqual(Uci.cible_machine.armv6l, nil, "pas de binaire ARMv6")
  helpers.assertEqual(Uci.cible_machine.mips, nil)
  helpers.assertEqual(Uci.cible_ffi.x64.linux, "x86_64")
  helpers.assertEqual(Uci.cible_ffi.x86.linux, "i686")
  helpers.assertEqual(Uci.cible_ffi.arm64.android, "arm64-v8a")
  helpers.assertEqual(Uci.cible_ffi.arm.linux, "armv7")
  helpers.assertEqual(Uci.cible_ffi.ppc, nil)
  helpers.assertEqual(Uci.abi_depuis_machine, nil, "detection Android unifiee")
  return helpers.assertEqual(Uci.arch_depuis_machine, nil, "detection Linux unifiee")
end))
push(helpers.runTest("Linux : bin/linux-<arch>/stockfish en tete, repli sur stockfish", function()
  local ancien_est, ancienne_machine = Uci.est_android, Uci.machine
  local ok, err = pcall(function()
    Uci.est_android = function()
      return false
    end
    Uci.machine = function()
      return "x86_64"
    end
    local base = dossier_temporaire()
    ecrire_binaire(tostring(base) .. "/bin/linux-x86_64/stockfish", moteur_factice)
    ecrire_binaire(tostring(base) .. "/stockfish", moteur_factice)
    return avec_repertoire(base, function()
      local cible = Uci.cible()
      helpers.assertEqual(cible.plateforme, "linux")
      helpers.assertEqual(cible.nom, "x86_64")
      local attendu, bibliotheque = Uci.binaire_embarque()
      helpers.assertFalse(bibliotheque, "un executable, pas une bibliotheque")
      helpers.assertTrue(attendu and attendu:match("bin/linux%-x86_64/stockfish$") ~= nil, "emplacement attendu : " .. tostring(tostring(attendu)))
      helpers.assertEqual(Uci.candidats()[1], attendu, "le binaire du plugin passe avant stockfish du PATH")
      helpers.assertEqual(Uci.localiser_binaire(), attendu)
      os.remove(attendu)
      return helpers.assertEqual(Uci.localiser_binaire(), "stockfish", "sans binaire pour l'arch, repli sur stockfish")
    end)
  end)
  Uci.est_android, Uci.machine = ancien_est, ancienne_machine
  if not (ok) then
    return error(err)
  end
end))
push(helpers.runTest("macOS : aucun binaire embarque, repli sur le PATH", function()
  local ancien_linux = Uci.est_linux
  local ok, err = pcall(function()
    Uci.est_linux = function()
      return false
    end
    helpers.assertEqual(Uci.cible(), nil)
    helpers.assertEqual(Uci.binaire_embarque(), nil)
    local _list_0 = Uci.candidats()
    for _index_0 = 1, #_list_0 do
      local c = _list_0[_index_0]
      helpers.assertFalse(c:match("bin/linux%-") ~= nil, "candidat Linux sur macOS : " .. tostring(c))
    end
  end)
  Uci.est_linux = ancien_linux
  if not (ok) then
    return error(err)
  end
end))
push(helpers.runTest("Android : .so du plugin sans bit executable, jamais nativeLibraryDir", function()
  local ancien_android = package.loaded["android"]
  local ancien_est, ancien_abi = Uci.est_android, Uci.abi_android
  local ok, err = pcall(function()
    package.loaded["android"] = {
      nativeLibraryDir = "/data/app/lib"
    }
    Uci.est_android = function()
      return true
    end
    Uci.abi_android = function()
      return "arm64-v8a"
    end
    return avec_repertoire(dossier_temporaire(), function()
      local cible = Uci.cible()
      helpers.assertEqual(cible.plateforme, "android")
      helpers.assertEqual(cible.nom, "arm64-v8a")
      local lib, bibliotheque = Uci.binaire_embarque()
      helpers.assertTrue(bibliotheque, "une bibliotheque .so, pas un executable")
      helpers.assertTrue(lib and lib:match("bin/android%-arm64%-v8a/libstockfish%.so$"), "emplacement attendu : " .. tostring(tostring(lib)))
      ecrire_binaire(lib, "bibliotheque factice", false)
      local liste = Uci.candidats()
      helpers.assertEqual(liste[1], lib, "la .so du plugin est en tete")
      for _index_0 = 1, #liste do
        local c = liste[_index_0]
        helpers.assertFalse(c == "/data/app/lib/libstockfish.so", "aucun candidat nativeLibraryDir : " .. tostring(c))
      end
      return helpers.assertEqual(Uci.localiser_binaire(), lib, "un .so non executable doit etre accepte (dlopen, pas execve)")
    end)
  end)
  package.loaded["android"] = ancien_android
  Uci.est_android, Uci.abi_android = ancien_est, ancien_abi
  if not (ok) then
    return error(err)
  end
end))
push(helpers.runTest("bibliotheque_privee : copie le .so dans le dossier de l'app, une seule fois", function()
  local ancien_android = package.loaded["android"]
  local ancien_est = Uci.est_android
  local base = dossier_temporaire()
  local prive = tostring(base) .. "/app-files"
  local source = tostring(base) .. "/plugin/libstockfish.so"
  os.execute("mkdir -p '" .. tostring(prive) .. "'")
  ecrire_binaire(source, "contenu du moteur", false)
  local ok, err = pcall(function()
    package.loaded["android"] = {
      dir = prive
    }
    Uci.est_android = function()
      return true
    end
    local dest = Uci.bibliotheque_privee(source)
    helpers.assertEqual(dest, tostring(prive) .. "/libstockfish.so")
    local f = io.open(dest, "rb")
    helpers.assertTrue(f ~= nil, "la copie doit exister")
    helpers.assertEqual(f:read("*a"), "contenu du moteur")
    f:close()
    ecrire_binaire(source, "XXXXXXXXXXXXXXXXX", false)
    Uci.bibliotheque_privee(source)
    f = io.open(dest, "rb")
    helpers.assertEqual(f:read("*a"), "contenu du moteur", "copie reutilisee si taille identique")
    return f:close()
  end)
  package.loaded["android"] = ancien_android
  Uci.est_android = ancien_est
  if not (ok) then
    return error(err)
  end
end))
push(helpers.runTest("mort! : detecte un fils tue, le reap, et fermer! reste sur", function()
  local chemin = trouver_chemin("cat")
  if not (chemin) then
    print("(cat introuvable : test sauté)")
    return 
  end
  local t, err = Uci.transport_processus(chemin)
  helpers.assertTrue(type(t) == "table", "transport_processus a echoué : " .. tostring(tostring(err)))
  ffi.C.kill(t.pid, 9)
  local mort = false
  local essais = 0
  while not mort and essais < 500 do
    mort = t:mort()
    pcall(function()
      return ffi.C.usleep(10000)
    end)
    essais = essais + 1
  end
  helpers.assertTrue(mort, "mort! doit voir le fils tue")
  helpers.assertEqual(t.pid, nil, "le fils doit etre reapé")
  t:fermer()
  return helpers.assertTrue(t.ferme)
end))
if not helpers.report(results) then
  os.exit(1)
end
return print("All tests passed")
