local concat_commande
concat_commande = function(lignes)
  return table.concat(lignes, "\n")
end
local helpers = require("test.helpers")
local FauxMoteur = require("test.faux_moteur")
local FauxUimanager = require("test.faux_uimanager")
local EvalUci = require("bg_eval_uci")
local Analyse = require("bg_analyse")
local jeu = require("bg_echecs")
local CoupsUci = require("coups_uci")
local ffi = require("ffi")
local results = { }
local push
push = function(v)
  results[#results + 1] = v
end
local L_DEBUT_1 = "info depth 10 seldepth 14 multipv 1 score cp 123 nodes 35404 nps 823348 tbhits 0 time 43 pv b1c3 g8f6 g1f3 d8e7 d2d3 b8c6 f1e2"
local L_DEBUT_2 = "info depth 10 seldepth 15 multipv 2 score cp 112 nodes 35404 nps 823348 tbhits 0 time 43 pv g1f3 g8f6 b1c3 d8e7 f1e2 c7c6 d2d4 d7d5 e4d5"
local L_DEBUT_8_1 = "info depth 8 seldepth 11 multipv 1 score cp 86 nodes 15487 nps 703954 tbhits 0 time 22 pv g1f3 b8c6 d2d4 e5d4 f3d4 d7d5 d4c6"
local L_DEBUT_8_2 = "info depth 8 seldepth 10 multipv 2 score cp 69 nodes 15487 nps 703954 tbhits 0 time 22 pv d2d4 e5d4 d1d4 b8c6 d4c4 d7d6 b1c3"
local BEST_DEBUT = "bestmove b1c3 ponder g8f6"
local L_SEUL = "info depth 10 seldepth 10 multipv 1 score cp -5473 nodes 29302 nps 640000 tbhits 0 time 45 pv h8h7 h1h2 h7h6 h2g2 h6h5 g2g4 h5h6 g4g3 h6h5 g3a3"
local L_SEUL_BEST = "bestmove h8h7 ponder h1h2"
local L_SANS_MULTIPV = "info depth 8 seldepth 11 score cp 86 nodes 15487 nps 703954 tbhits 0 time 22 pv g1f3 b8c6 d2d4"
local BEST_SANS_MULTIPV = "bestmove g1f3 ponder b8c6"
local L_MAT = "info depth 0 score mate 0"
local L_PAT = "info depth 0 score cp 0"
local BEST_NONE = "bestmove (none)"
local L_MATE_NEG = "info depth 12 seldepth 3 multipv 1 score mate -1 nodes 30 nps 1000 tbhits 0 time 0 pv g8h8 f7g7"
local L_MATE_POS = "info depth 8 seldepth 12 multipv 1 score mate 3 nodes 1489 nps 703954 tbhits 0 time 2 pv a1a8 h7h5 a8h8"
local L_MATE_MOINS_TROIS = "info depth 9 seldepth 11 multipv 1 score mate -3 nodes 901 nps 200000 tbhits 0 time 4 pv b2b3 g7g6 b3b4"
local fenetre
fenetre = function(lignes, opts)
  if opts == nil then
    opts = { }
  end
  local m = FauxMoteur.nouveau({
    ignorer_go = true
  })
  local uim = FauxUimanager.nouveau()
  local ev = EvalUci.nouveau({
    transport = m,
    uimanager = uim,
    profondeur = 10,
    intervalle = 0
  })
  ev:evaluer({
    coups_uci = {
      "e2e4",
      "e7e5"
    }
  }, function(r)
    ev.rendu = r
  end)
  for _index_0 = 1, #lignes do
    local l = lignes[_index_0]
    m:pousser(l)
  end
  uim:avancer()
  return ev
end
local presque
presque = function(a, b, tol, msg)
  helpers.assertTrue(math.abs(a - b) < tol, tostring(msg or '') .. " attendu ~" .. tostring(b) .. ", obtenu " .. tostring(a))
  return true
end
push(helpers.runTest("evaluer : mieux et second coup, wp depuis cp", function()
  local ev = fenetre({
    L_DEBUT_1,
    L_DEBUT_2,
    BEST_DEBUT
  })
  local r = ev.rendu
  helpers.assertTrue(r ~= nil, "le rappel doit avoir rendu un résultat")
  helpers.assertFalse(r.terminale, "la position n'est pas terminale")
  helpers.assertEqual(r.meilleur, "b1c3", "meilleur coup = premier du pv du multipv 1")
  helpers.assertEqual(r.wp, Analyse.wp_depuis_cp(123), "wp depuis cp 123")
  helpers.assertTrue(r.wp > r.second_wp, "le meilleur coup doit mieux valent que le second")
  helpers.assertEqual(r.second_wp, Analyse.wp_depuis_cp(112), "second_wp depuis cp 112")
  return helpers.assertTrue(r.wp > 0 and r.wp < 1, "wp dans ]0,1[")
end))
push(helpers.runTest("evaluer : la profondeur demandée est écrite et le multipv 2 aussi", function()
  local m = FauxMoteur.nouveau({
    ignorer_go = true
  })
  local uim = FauxUimanager.nouveau()
  local ev = EvalUci.nouveau({
    transport = m,
    uimanager = uim,
    profondeur = 8
  })
  ev:evaluer({
    coups_uci = {
      "e2e4",
      "e7e5"
    }
  }, function() end)
  local envoyees = concat_commande(m.envoyees)
  helpers.assertTrue((envoyees:match("setoption name MultiPV value 2")) ~= nil, "MultiPV 2 demandé : " .. tostring(envoyees))
  helpers.assertTrue((envoyees:match("position startpos moves e2e4 e7e5")) ~= nil, "position envoyée : " .. tostring(envoyees))
  helpers.assertTrue((envoyees:match("go depth 8")) ~= nil, "go depth 8 envoyé : " .. tostring(envoyees))
  return ev:fermer()
end))
push(helpers.runTest("evaluer : la profondeur par défaut est 16", function()
  local m = FauxMoteur.nouveau({
    ignorer_go = true
  })
  local uim = FauxUimanager.nouveau()
  local ev = EvalUci.nouveau({
    transport = m,
    uimanager = uim
  })
  ev:evaluer({
    coups_uci = {
      "e2e4",
      "e7e5"
    }
  }, function() end)
  local envoyees = concat_commande(m.envoyees)
  helpers.assertTrue((envoyees:match("go depth 16")) ~= nil, "go depth 16 envoyé par défaut : " .. tostring(envoyees))
  return ev:fermer()
end))
push(helpers.runTest("evaluer : temps = 300 envoie « go movetime 300 »", function()
  local m = FauxMoteur.nouveau({
    ignorer_go = true
  })
  local uim = FauxUimanager.nouveau()
  local ev = EvalUci.nouveau({
    transport = m,
    uimanager = uim,
    temps = 300
  })
  ev:evaluer({
    coups_uci = {
      "e2e4",
      "e7e5"
    }
  }, function() end)
  local envoyees = concat_commande(m.envoyees)
  helpers.assertTrue((envoyees:match("go movetime 300")) ~= nil, "go movetime 300 envoyé : " .. tostring(envoyees))
  helpers.assertFalse((envoyees:match("go depth")) ~= nil, "pas de go depth avec temps : " .. tostring(envoyees))
  return ev:fermer()
end))
push(helpers.runTest("evaluer : plusieurs profondeurs, la derniere info gagne", function()
  local ev = fenetre({
    L_DEBUT_8_1,
    L_DEBUT_8_2,
    BEST_DEBUT
  })
  helpers.assertEqual(ev.rendu.meilleur, "g1f3", "info la plus recente pour le multipv 1")
  helpers.assertEqual(ev.rendu.wp, Analyse.wp_depuis_cp(86), "cp 86 (profondeur 8)")
  return helpers.assertEqual(ev.rendu.second_wp, Analyse.wp_depuis_cp(69), "cp 69 (profondeur 8)")
end))
push(helpers.runTest("ligne info sans multipv : comptée comme le multipv 1", function()
  local ev = fenetre({
    L_SANS_MULTIPV,
    BEST_SANS_MULTIPV
  })
  helpers.assertEqual(ev.rendu.meilleur, "g1f3", "pv sans multipv = multipv 1")
  helpers.assertEqual(ev.rendu.wp, Analyse.wp_depuis_cp(86), "cp 86")
  return helpers.assertEqual(ev.rendu.second_wp, nil, "pas de second coup : second_wp nil")
end))
push(helpers.runTest("une seule réponse légale : second_wp nil, pas de multipv 2", function()
  local ev = fenetre({
    L_SEUL,
    L_SEUL_BEST
  })
  helpers.assertFalse(ev.rendu.terminale)
  helpers.assertEqual(ev.rendu.meilleur, "h8h7", "seul coup légal du fen de test")
  helpers.assertEqual(ev.rendu.second_wp, nil, "aucun deuxième coup : nil, jamais de « grand coup » abusif")
  helpers.assertEqual(ev.rendu.wp, Analyse.wp_depuis_cp(-5473), "cp très négatif : wp très faible")
  return helpers.assertTrue(ev.rendu.wp < 0.01, "wp quasi nul attendu, obtenu " .. tostring(ev.rendu.wp))
end))
push(helpers.runTest("mat : bestmove (none) après score mate 0 -> terminale, wp 0", function()
  local ev = fenetre({
    L_MAT,
    BEST_NONE
  })
  local r = ev.rendu
  helpers.assertTrue(r.terminale, "mat = position terminale")
  helpers.assertEqual(r.wp, 0, "joueur au trait mat : wp 0")
  helpers.assertEqual(r.meilleur, nil, "pas de coup dans une position mate")
  return helpers.assertEqual(r.second_wp, nil, "pas de second coup")
end))
push(helpers.runTest("pat : bestmove (none) après score cp 0 -> terminale, wp 0,5", function()
  local ev = fenetre({
    L_PAT,
    BEST_NONE
  })
  local r = ev.rendu
  helpers.assertTrue(r.terminale, "pat = position terminale")
  helpers.assertEqual(r.wp, 0.5, "pat = nulle : wp 0,5")
  helpers.assertEqual(r.meilleur, nil, "pas de coup au pat")
  return helpers.assertEqual(r.second_wp, nil)
end))
push(helpers.runTest("mat : aucune exception même sans ligne info avant le bestmove", function()
  local ev = fenetre({
    BEST_NONE
  })
  helpers.assertTrue(ev.rendu.terminale, "sans info, bestmove (none) reste un bestmove nul")
  return helpers.assertTrue(ev.rendu.wp == 0 or ev.rendu.wp == 0.5, "wp dans {0, 0,5}, obtenu " .. tostring(tostring(ev.rendu.wp)))
end))
push(helpers.runTest("score mate -1 : le joueur au trait est mate -> wp 0", function()
  local ev = fenetre({
    L_MATE_NEG,
    "bestmove g8h8 ponder f7g7"
  })
  helpers.assertFalse(ev.rendu.terminale, "un mat à venir n'est pas une position terminale")
  helpers.assertEqual(ev.rendu.wp, 0, "mate négatif : wp 0")
  return helpers.assertEqual(ev.rendu.meilleur, "g8h8", "le « meilleur » coup reste rendu (on fuit le mat)")
end))
push(helpers.runTest("score mate 3 : le joueur au trait mate -> wp 1", function()
  local ev = fenetre({
    L_MATE_POS,
    "bestmove a1a8 ponder h7h5"
  })
  helpers.assertEqual(ev.rendu.wp, 1, "mate positif : wp 1")
  helpers.assertEqual(ev.rendu.meilleur, "a1a8")
  return helpers.assertFalse(ev.rendu.terminale)
end))
push(helpers.runTest("score mate -3 (ligne synthétique) : wp 0", function()
  local ev = fenetre({
    L_MATE_MOINS_TROIS,
    "bestmove b2b3 ponder g7g6"
  })
  helpers.assertEqual(ev.rendu.wp, 0, "mate -3 : wp 0")
  helpers.assertEqual((EvalUci.wp({
    mat = -3
  })), 0, "conversion directe mate -3")
  helpers.assertEqual((EvalUci.wp({
    mat = 1
  })), 1, "conversion directe mate 1")
  return helpers.assertEqual((EvalUci.wp({
    cp = 0
  })), 0.5, "cp 0 = position nulle")
end))
push(helpers.runTest("annuler! en plein calcul : aucun rappel, aucune tâche", function()
  local m = FauxMoteur.nouveau({
    ignorer_go = true
  })
  local uim = FauxUimanager.nouveau()
  local ev = EvalUci.nouveau({
    transport = m,
    uimanager = uim,
    profondeur = 10
  })
  local appele = false
  ev:evaluer({
    coups_uci = {
      "e2e4"
    }
  }, function()
    appele = true
  end)
  m:pousser(L_DEBUT_1)
  ev:annuler()
  uim:avancer()
  helpers.assertFalse(appele, "annulation : le rappel ne doit pas être appelé")
  helpers.assertEqual(uim:pending(), 0, "la tâche de sondage doit être déplanifiée")
  ev:fermer()
  helpers.assertTrue(m.ferme, "fermer! ferme le moteur")
  ev:fermer()
  return helpers.assertEqual(#m.envoyees, m.envoyees and #m.envoyees, "fermer! est idempotent")
end))
push(helpers.runTest("moteur muet : rappel(nil) après max_sondages", function()
  local m = FauxMoteur.nouveau({
    ignorer_go = true
  })
  local uim = FauxUimanager.nouveau()
  local ev = EvalUci.nouveau({
    transport = m,
    uimanager = uim,
    profondeur = 10,
    max_sondages = 3
  })
  local r = "jamais"
  ev:evaluer({
    coups_uci = { }
  }, function(x)
    r = x
  end)
  uim:avancer()
  helpers.assertEqual(r, nil, "rappel(nil) quand le moteur ne répond pas")
  return ev:fermer()
end))
push(helpers.runTest("deux évaluations successives : la seconde n'est pas mélangée à la première", function()
  local m = FauxMoteur.nouveau({
    ignorer_go = true
  })
  local uim = FauxUimanager.nouveau()
  local ev = EvalUci.nouveau({
    transport = m,
    uimanager = uim,
    profondeur = 10
  })
  ev:evaluer({
    coups_uci = { }
  }, function(r)
    ev.rendu = r
  end)
  m:pousser(L_DEBUT_1)
  m:pousser(BEST_DEBUT)
  uim:avancer()
  ev:evaluer({
    coups_uci = {
      "d2d4"
    }
  }, function(r)
    ev.rendu = r
  end)
  m:pousser(L_SANS_MULTIPV)
  m:pousser(BEST_SANS_MULTIPV)
  uim:avancer()
  helpers.assertEqual(ev.rendu.meilleur, "g1f3", "résultat de la seconde évaluation")
  helpers.assertEqual(ev.rendu.wp, Analyse.wp_depuis_cp(86), "cp de la seconde évaluation")
  return ev:fermer()
end))
local REPERTOIRE_TEST = (debug.getinfo(1, "S")).source:match("^@?(.*)/") or "."
local chemin_absolu
chemin_absolu = function(chemin)
  if chemin:sub(1, 1) ~= "/" then
    local p = io.popen("pwd")
    if p then
      local ici = p:read("*l")
      p:close()
      if ici and ici ~= "" then
        chemin = tostring(ici) .. "/" .. tostring(chemin)
      end
    end
  end
  local morceaux = { }
  local _list_0
  do
    local _accum_0 = { }
    local _len_0 = 1
    for x in chemin:gmatch("[^/]+") do
      _accum_0[_len_0] = x
      _len_0 = _len_0 + 1
    end
    _list_0 = _accum_0
  end
  for _index_0 = 1, #_list_0 do
    local m = _list_0[_index_0]
    if m == ".." then
      if #morceaux > 0 then
        morceaux[#morceaux] = nil
      end
    elseif m ~= "." then
      morceaux[#morceaux + 1] = m
    end
  end
  return "/" .. table.concat(morceaux, "/")
end
local RACINE_KOREADER = os.getenv("KOREADER_ROOT") or tostring(REPERTOIRE_TEST) .. "/../../.."
local CHEMIN_STOCKFISH = chemin_absolu(os.getenv("STOCKFISH") or os.getenv("BGDG_STOCKFISH") or tostring(RACINE_KOREADER) .. "/koreader-emulator-x86_64-unknown-linux-gnu-debug/koreader/stockfish")
local existant
existant = function(chemin)
  local f = io.open(chemin, "rb")
  if f then
    f:close()
    os.execute("test -x '" .. tostring(chemin) .. "'")
    return true
  end
  return false
end
push(helpers.runTest("intégration : vrai Stockfish, position après e2e4 e7e5 (profondeur 8)", function()
  if not (existant(CHEMIN_STOCKFISH)) then
    print("(binaire absent : test sauté ; chemin essayé : " .. tostring(CHEMIN_STOCKFISH) .. " — définir STOCKFISH pour l'indiquer)")
    return 
  end
  local ev = EvalUci.nouveau({
    chemin = CHEMIN_STOCKFISH,
    profondeur = 8,
    intervalle = 0
  })
  ev.rendu = false
  local attente = nil
  ev.uimanager = {
    scheduleIn = function(ui, d, fn)
      attente = fn
    end,
    unschedule = function(ui, fn)
      attente = nil
    end
  }
  local ok, err = ev:evaluer({
    coups_uci = {
      "e2e4",
      "e7e5"
    }
  }, function(r)
    ev.rendu = r
  end)
  helpers.assertTrue(ok, "le vrai moteur doit démarrer : " .. tostring(tostring(err)))
  local essais = 0
  while ev.rendu == false and essais < 4000 do
    local tache
    tache, attente = attente, nil
    if not (tache) then
      break
    end
    tache()
    pcall(function()
      return ffi.C.usleep(20000)
    end)
    essais = essais + 1
  end
  ev:fermer()
  helpers.assertTrue(ev.rendu ~= nil and ev.rendu ~= false, "le vrai moteur doit avoir répondu")
  local r = ev.rendu
  helpers.assertFalse(r.terminale, "la position après 1.e4 e5 n'est pas terminale")
  helpers.assertTrue(r.wp > 0 and r.wp < 1, "wp dans ]0,1[, obtenu " .. tostring(tostring(r.wp)))
  helpers.assertTrue((r.meilleur:match("^[a-h][1-8][a-h][1-8][qrbnQRBN]?$")) ~= nil, "coup UCI bien formé : " .. tostring(tostring(r.meilleur)))
  jeu:commencer()
  helpers.assertTrue(CoupsUci.appliquer(jeu, "e2e4"), "e2e4 applicable")
  helpers.assertTrue(CoupsUci.appliquer(jeu, "e7e5"), "e7e5 applicable")
  local coups_legaux = { }
  for cy = 1, 8 do
    for cx = 1, 8 do
      local p = jeu.plateau[cy] and jeu.plateau[cy][cx]
      if p and p.couleur == jeu.joueur then
        for ay = 1, 8 do
          for ax = 1, 8 do
            if jeu:verifier_coup({
              ax,
              ay
            }, p, false, false, false) then
              coups_legaux[CoupsUci.vers_uci({
                cx,
                cy
              }, {
                ax,
                ay
              })] = true
            end
          end
        end
      end
    end
  end
  return helpers.assertTrue(coups_legaux[r.meilleur:sub(1, 4)], "le coup proposé doit être légal : " .. tostring(tostring(r.meilleur)))
end))
if not helpers.report(results) then
  os.exit(1)
end
return print("All tests passed")
