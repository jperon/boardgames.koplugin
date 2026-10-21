local helpers = require("test.helpers")
local faux = require("test.faux_koreader")
package.loaded["ui/widget/iconwidget"] = faux.widget()
package.loaded["ui/widget/textboxwidget"].setText = function() end
package.loaded["ffi/blitbuffer"] = {
  COLOR_BLACK = 0x000000,
  COLOR_WHITE = 0xFFFFFF,
  new = function(l, h)
    return {
      fill = (function() end),
      getWidth = function()
        return (l or 0)
      end,
      getHeight = function()
        return (h or 0)
      end,
      setRotation = (function() end),
      paintCircle = (function() end),
      paintRect = (function() end),
      free = (function() end)
    }
  end
}
local Reglages = require("bg_ouverture").Reglages
local store = { }
Reglages.data_dir = "./tests/tmp"
Reglages.new_settings = function(chemin)
  if not (store[chemin]) then
    store[chemin] = { }
  end
  local d = store[chemin]
  return {
    readSetting = function(_, cle)
      return d[cle]
    end,
    saveSetting = function(_, cle, v)
      d[cle] = v
    end,
    flush = function()
      return true
    end,
    close = function()
      return true
    end
  }
end
os.execute("mkdir -p tests/tmp")
local Analyse = require("bg_analyse")
local AnalyseUi = require("bg_analyse_ui")
local AiGo = require("ai_go")
local EvalGo = require("bg_eval_go")
local FauxUIM = require("test.faux_uimanager")
local Go = require("board_games_go")
local def = Go.def
local results = { }
local push
push = function(v)
  results[#results + 1] = v
end
local proches
proches = function(a, b, msg, eps)
  if eps == nil then
    eps = 1e-5
  end
  return helpers.assertTrue(math.abs(a - b) < eps, tostring(msg or '') .. " attendu " .. tostring(b) .. ", obtenu " .. tostring(a))
end
def.nouvelle_partie_humaine()
local vide
vide = function(n)
  local plateau = { }
  for y = 1, n do
    local ligne = { }
    for x = 1, n do
      ligne[x] = 0
    end
    plateau[y] = ligne
  end
  return plateau
end
local plateau_noir_devant
plateau_noir_devant = function()
  local p = vide(9)
  for y = 1, 9 do
    for x = 1, 2 do
      p[y][x] = 1
    end
  end
  return p
end
local plateau_plein
plateau_plein = function()
  local p = vide(5)
  for y = 1, 5 do
    for x = 1, 5 do
      p[y][x] = 1
    end
  end
  return p
end
local position
position = function(plateau, joueur, taille, opts)
  if opts == nil then
    opts = { }
  end
  return AiGo.nouveau({
    taille = taille or 5,
    plateau = plateau,
    joueur = joueur or 1,
    komi = opts.komi or 0,
    graine = 4242,
    adversaire_a_passe = opts.adversaire_a_passe or false
  })
end
local evaluateur
evaluateur = function(uim, opts)
  if opts == nil then
    opts = { }
  end
  return EvalGo.nouveau({
    uimanager = uim,
    tranche = opts.tranche or 5,
    budget_ms = opts.budget_ms or 40,
    echelle = def.echelle_analyse,
    coup_vers_brut = def.coup_vers_brut,
    horloge = opts.horloge
  })
end
local evaluer_etendre
evaluer_etendre = function(ev, demande, limite)
  if limite == nil then
    limite = 10000
  end
  local rendu, appels = nil, 0
  ev:evaluer(demande, function(r)
    appels = appels + 1
    rendu = r
  end)
  ev.uim:avancer(limite)
  return rendu, appels
end
local est_nom_case
est_nom_case = function(c)
  return type(c) == "string" and (c:match("^[a-hj-t]%d+$")) ~= nil
end
push(helpers.runTest("contrat : rappel unique, asynchrone, meilleur au format du journal", function()
  local uim = FauxUIM.nouveau()
  local t = 0
  local horloge
  horloge = function()
    t = t + 1
    return t
  end
  local ev = evaluateur(uim, {
    budget_ms = 60,
    horloge = horloge
  })
  local pos = position(vide(9), 1, 9, {
    komi = 7.5
  })
  local rendu = nil
  ev:evaluer({
    k = 0,
    position = pos
  }, function(r)
    rendu = r
  end)
  helpers.assertEqual(rendu, nil, "rien pendant l'appel (non bloquant)")
  helpers.assertEqual(uim:pending(), 1, "une tranche est planifiée")
  local etapes = 0
  while not rendu and etapes < 5000 do
    uim:avancer(1)
    etapes = etapes + 1
  end
  helpers.assertTrue(rendu ~= nil, "le rendu finit par arriver")
  helpers.assertTrue(etapes > 1, "plusieurs tranches sont nécessaires (n=" .. tostring(etapes) .. ")")
  helpers.assertFalse(rendu.terminale)
  helpers.assertTrue(rendu.wp >= 0 and rendu.wp <= 1, "wp dans [0,1]")
  helpers.assertTrue(est_nom_case(rendu.meilleur), "meilleur au format du journal : « " .. tostring(rendu.meilleur) .. " »")
  helpers.assertTrue(rendu.second_wp == nil or (rendu.second_wp >= 0 and rendu.second_wp <= 1), "second_wp dans [0,1]")
  uim:avancer()
  return helpers.assertEqual(ev.rappel, nil, "rappel consommé (appelé une seule fois)")
end))
push(helpers.runTest("wp : marge chinoise du joueur au trait (noir devant : wp > 0,5 ; blanc au trait : wp < 0,5)", function()
  local uim = FauxUIM.nouveau()
  local ev = evaluateur(uim, {
    budget_ms = 200
  })
  local p = plateau_noir_devant()
  helpers.assertEqual(AiGo.marge(position(p, 1, 9)), 81, "marge du noir (points chinois)")
  local pos_noir = position(p, 1, 9)
  local pos_blanc = position(p, 2, 9)
  helpers.assertTrue(#pos_noir:coups() > 1, "le noir a des coups de pierre")
  helpers.assertTrue(#pos_blanc:coups() > 1, "le blanc a des coups de pierre")
  local r_noir = evaluer_etendre(ev, {
    k = 0,
    position = pos_noir
  })
  local r_blanc = evaluer_etendre(ev, {
    k = 1,
    position = pos_blanc
  })
  helpers.assertTrue(r_noir ~= nil, "résultat rendu (noir au trait)")
  helpers.assertTrue(r_blanc ~= nil, "résultat rendu (blanc au trait)")
  helpers.assertTrue(r_noir.wp > 0.6, "noir au trait : wp = " .. tostring(r_noir.wp))
  helpers.assertTrue(r_blanc.wp < 0.4, "blanc au trait : wp = " .. tostring(r_blanc.wp))
  return proches(r_noir.wp, 1 - r_blanc.wp, "symétrie des deux wp", 0.1)
end))
push(helpers.runTest("position finie (deux passes) : terminale, aucun moteur, meilleur nil", function()
  local uim = FauxUIM.nouveau()
  local pos = position(plateau_plein(), 1, 5, {
    komi = 0,
    adversaire_a_passe = true
  })
  helpers.assertEqual(#(pos:coups()), 1, "seule la passe est légale")
  local moteur_appele = 0
  local ev = EvalGo.nouveau({
    uimanager = uim,
    tranche = 5,
    echelle = def.echelle_analyse,
    coup_vers_brut = def.coup_vers_brut,
    moteur = function(p, niveau, horloge)
      moteur_appele = moteur_appele + 1
      return nil
    end
  })
  local r = evaluer_etendre(ev, {
    k = 0,
    position = pos
  })
  helpers.assertEqual(moteur_appele, 0, "aucun moteur lancé sur une fin de partie")
  helpers.assertTrue(r ~= nil, "résultat rendu")
  helpers.assertTrue(r.terminale, "position terminale (" .. tostring(r.meilleur) .. ", " .. tostring(r.wp) .. ")")
  helpers.assertEqual(r.meilleur, nil, "pas de meilleur coup")
  helpers.assertEqual(r.second_wp, nil, "pas de second_wp")
  return helpers.assertTrue(r.wp > 0.9, "le noir mène : wp = " .. tostring(r.wp))
end))
push(helpers.runTest("quasi-terminale (plateau plein) : aucun plantage, meilleur = pass", function()
  local uim = FauxUIM.nouveau()
  local ev = evaluateur(uim)
  local pos = position(plateau_plein(), 1, 5, {
    komi = 0
  })
  local r = evaluer_etendre(ev, {
    k = 0,
    position = pos
  })
  helpers.assertTrue(r ~= nil, "résultat rendu")
  helpers.assertFalse(r.terminale, "ce n'est pas une fin de partie")
  helpers.assertEqual(r.meilleur, "pass", "la passe est annoncée")
  return helpers.assertTrue(r.wp > 0.9, "le noir mène : wp = " .. tostring(r.wp))
end))
push(helpers.runTest("annuler! : plus de rappel, plus de tâche planifiée", function()
  local uim = FauxUIM.nouveau()
  local ev = evaluateur(uim, {
    budget_ms = 200
  })
  local rendu = nil
  ev:evaluer({
    k = 0,
    position = position(vide(9), 1, 9, {
      komi = 7.5
    })
  }, function(r)
    rendu = r
  end)
  ev:annuler()
  uim:avancer()
  helpers.assertEqual(rendu, nil, "annulation : aucun rappel")
  return helpers.assertEqual(uim:pending(), 0, "aucune tâche planifiée")
end))
push(helpers.runTest("fermer! est idempotent, une évaluation repart ensuite", function()
  local uim = FauxUIM.nouveau()
  local ev = evaluateur(uim)
  ev:fermer()
  ev:fermer()
  local r = evaluer_etendre(ev, {
    k = 0,
    position = position(plateau_noir_devant(), 1, 9)
  })
  helpers.assertTrue(r ~= nil, "une nouvelle évaluation fonctionne")
  return helpers.assertTrue(r.wp > 0.6, "wp du noir au trait")
end))
push(helpers.runTest("creer_evaluateur : def du Go -> bg_eval_go, Othello -> bg_eval_search", function()
  local uim = FauxUIM.nouveau()
  local ev_go = AnalyseUi.creer_evaluateur({
    def = def
  }, {
    uimanager = uim,
    deporte = false
  })
  helpers.assertTrue(ev_go ~= nil, "évaluateur Go créé")
  helpers.assertEqual(getmetatable(ev_go), EvalGo, "évaluateur du Go : bg_eval_go")
  local othello = require("board_games_othello").def
  helpers.assertEqual(type(othello.evaluateur_analyse), "nil", "l'Othello n'a pas de crochet")
  local ev_oth = AnalyseUi.creer_evaluateur({
    def = othello
  }, {
    uimanager = uim,
    deporte = false
  })
  helpers.assertTrue(ev_oth ~= nil, "évaluateur Othello créé")
  local EvalSearch = require("bg_eval_search")
  helpers.assertEqual(getmetatable(ev_oth), EvalSearch, "Othello : toujours bg_eval_search")
  local ForkEval = require("bg_eval_fork")
  local ev_deporte = AnalyseUi.creer_evaluateur({
    def = def
  }, {
    uimanager = uim
  })
  helpers.assertEqual(getmetatable(ev_deporte), ForkEval, "évaluateur du Go déporté")
  helpers.assertTrue(ev_deporte.fabrique ~= nil, "fabrique directe embarquée")
  pcall((function()
    return ev_deporte:fermer()
  end))
  local r = evaluer_etendre(ev_go, {
    k = 0,
    position = def.position_ia()
  })
  helpers.assertTrue(r ~= nil, "résultat rendu sur une position du def")
  helpers.assertTrue(est_nom_case(r.meilleur), "meilleur au journal : « " .. tostring(r.meilleur) .. " »")
  return helpers.assertTrue(r.wp >= 0 and r.wp <= 1, "wp dans [0,1]")
end))
local COUPS = {
  "e5",
  "d5",
  "e4",
  "f4",
  "e6",
  "d6"
}
push(helpers.runTest("session complète : partie 9x9 de 6 coups, 7 positions évaluées", function()
  local uim = FauxUIM.nouveau()
  uim.dialogues, uim.fermes = { }, { }
  uim.show = function(_, w)
    uim.dialogues[#uim.dialogues + 1] = w
  end
  uim.close = function(_, w)
    uim.fermes[#uim.fermes + 1] = w
  end
  def.nouvelle_partie_humaine()
  helpers.assertTrue(def.rejouer(COUPS, "rejeu du journal de la partie"))
  helpers.assertEqual(#def.coups(), 6, "6 coups au journal")
  local base = {
    def = def
  }
  local partie = {
    jeu = "go",
    date = "2026-10-16",
    coups = (function()
      local _accum_0 = { }
      local _len_0 = 1
      for _index_0 = 1, #COUPS do
        local c = COUPS[_index_0]
        _accum_0[_len_0] = c
        _len_0 = _len_0 + 1
      end
      return _accum_0
    end)()
  }
  local uim_eval = FauxUIM.nouveau()
  local ev = EvalGo.nouveau({
    uimanager = uim_eval,
    tranche = 5,
    budget_ms = 40,
    echelle = def.echelle_analyse,
    coup_vers_brut = def.coup_vers_brut
  })
  local session = AnalyseUi.lancer(base, partie, {
    evaluateur = ev,
    uimanager = uim,
    forcer = true,
    progression = (function() end),
    fin = (function() end)
  })
  helpers.assertTrue(session ~= nil, "session créée")
  local tours = 0
  while not session.fini and tours < 5000 do
    if not (uim:pending() > 0 or uim_eval:pending() > 0) then
      break
    end
    uim:avancer()
    uim_eval:avancer()
    tours = tours + 1
  end
  helpers.assertTrue(session.fini, "session terminée par la boucle (" .. tostring(tours) .. " tours)")
  helpers.assertEqual(session.erreur, nil, "aucune erreur")
  helpers.assertEqual(session.k, 7, "7 positions évaluées (position initiale comprise)")
  local anns = session.resultat.annotations
  helpers.assertEqual(#anns, 6, "une annotation par coup")
  for _index_0 = 1, #anns do
    local a = anns[_index_0]
    helpers.assertTrue(a.wp_avant >= 0 and a.wp_avant <= 1, "wp_avant dans [0,1]")
    helpers.assertTrue(est_nom_case(a.meilleur), "meilleur au journal : « " .. tostring(a.meilleur) .. " »")
    helpers.assertEqual(a.coup, COUPS[a.k + 1], "coup " .. tostring(a.k + 1) .. " : " .. tostring(a.coup))
  end
end))
if not helpers.report(results) then
  os.exit(1)
end
return print("All tests passed")
