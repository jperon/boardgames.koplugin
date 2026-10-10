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
push(helpers.runTest("emplacements! : liste les chemins essayés (dont resources/bin/stockfish)", function()
  local liste = Uci.emplacements()
  helpers.assertEqual(type(liste), "table", "emplacements! doit renvoyer une liste")
  local trouve = false
  for _index_0 = 1, #liste do
    local e = liste[_index_0]
    if e == "resources/bin/stockfish" then
      trouve = true
    end
  end
  helpers.assertTrue(trouve, "resources/bin/stockfish absent de la liste")
  trouve = false
  for _index_0 = 1, #liste do
    local e = liste[_index_0]
    if e == "stockfish" then
      trouve = true
    end
  end
  return helpers.assertTrue(trouve, "stockfish absent de la liste")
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
push(helpers.runTest("localiser_binaire! : ordre des candidats respecté", function()
  local base = dossier_temporaire()
  ecrire_binaire(tostring(base) .. "/resources/bin/stockfish", moteur_factice)
  ecrire_binaire(tostring(base) .. "/stockfish", moteur_factice)
  ecrire_binaire(tostring(base) .. "/koreader/stockfish", moteur_factice)
  return avec_repertoire(base, function()
    helpers.assertEqual(Uci.localiser_binaire(), "resources/bin/stockfish", "resources/bin en tête")
    os.remove(tostring(base) .. "/resources/bin/stockfish")
    helpers.assertEqual(Uci.localiser_binaire(), "stockfish", "stockfish ensuite")
    os.remove(tostring(base) .. "/stockfish")
    return helpers.assertEqual(Uci.localiser_binaire(), "koreader/stockfish", "koreader/stockfish en dernier")
  end)
end))
if not helpers.report(results) then
  os.exit(1)
end
return print("All tests passed")
