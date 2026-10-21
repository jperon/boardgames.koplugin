local helpers = require("test.helpers")
require("test.faux_koreader")
local Analyse = require("bg_analyse")
local EvalSearch = require("bg_eval_search")
local FauxUIM = require("test.faux_uimanager")
local Morpion = require("test.jeu_morpion")
local exp
exp = math.exp
local results = { }
local push
push = function(v)
  results[#results + 1] = v
end
local proche
proche = function(a, b, msg, eps)
  if eps == nil then
    eps = 1e-5
  end
  return helpers.assertTrue(math.abs(a - b) < eps, tostring(msg or '') .. " attendu " .. tostring(b) .. ", obtenu " .. tostring(a))
end
local K = 20
local Valeurs = { }
Valeurs.__index = Valeurs
Valeurs.nouveau = function(vals)
  return setmetatable({
    vals = vals,
    trait = 1,
    pile = { }
  }, Valeurs)
end
Valeurs.coups = function(self)
  local joues = { }
  local _list_0 = self.pile
  for _index_0 = 1, #_list_0 do
    local m = _list_0[_index_0]
    joues[m] = true
  end
  local _accum_0 = { }
  local _len_0 = 1
  for m in pairs(self.vals) do
    if not joues[m] then
      _accum_0[_len_0] = m
      _len_0 = _len_0 + 1
    end
  end
  return _accum_0
end
Valeurs.jouer = function(self, m)
  self.pile[#self.pile + 1] = m
  self.trait = 3 - self.trait
end
Valeurs.annuler = function(self)
  table.remove(self.pile)
  self.trait = 3 - self.trait
end
Valeurs.evaluer = function(self)
  local s = 0
  for i, m in ipairs(self.pile) do
    s = s + ((i % 2 == self.trait) and self.vals[m] or -self.vals[m])
  end
  return s
end
Valeurs.hachage = function(self)
  local h = 0
  local _list_0 = self.pile
  for _index_0 = 1, #_list_0 do
    local m = _list_0[_index_0]
    h = (h * 31 + #m) % 1000003
  end
  return h, 1
end
Valeurs.fin = function(self)
  return nil
end
local brut_valeur
brut_valeur = function(coup)
  return coup
end
local evaluer_etendre
evaluer_etendre = function(ev, demande, limite)
  if limite == nil then
    limite = 10000
  end
  local rendu = nil
  local appels = 0
  ev:evaluer(demande, function(r)
    appels = appels + 1
    rendu = r
  end)
  ev.uim:avancer(limite)
  return rendu, appels
end
push(helpers.runTest("position normale : wp, meilleur coup brut et second_wp", function()
  local uim = FauxUIM.nouveau()
  local ev = EvalSearch.nouveau({
    uimanager = uim,
    tranche = 50,
    profondeur = 1,
    echelle = K,
    coup_vers_brut = brut_valeur
  })
  local rendu, appels = evaluer_etendre(ev, {
    k = 0,
    position = Valeurs.nouveau({
      a = 50,
      b = 10
    })
  })
  helpers.assertEqual(appels, 1, "le rappel est appelé une fois")
  helpers.assertFalse(rendu.terminale)
  helpers.assertEqual(rendu.meilleur, "a")
  proche(rendu.wp, Analyse.wp_depuis_score(50, K), "wp du meilleur")
  return proche(rendu.second_wp, Analyse.wp_depuis_score(10, K), "second_wp")
end))
push(helpers.runTest("un seul coup légal : second_wp nil (pas de grand coup abusif)", function()
  local uim = FauxUIM.nouveau()
  local ev = EvalSearch.nouveau({
    uimanager = uim,
    tranche = 50,
    profondeur = 1,
    echelle = K,
    coup_vers_brut = brut_valeur
  })
  local rendu = evaluer_etendre(ev, {
    k = 3,
    position = Valeurs.nouveau({
      un = 7
    })
  })
  helpers.assertFalse(rendu.terminale)
  helpers.assertEqual(rendu.meilleur, "un")
  helpers.assertEqual(rendu.second_wp, nil, "aucun deuxième coup")
  return proche(rendu.wp, Analyse.wp_depuis_score(7, K), "wp")
end))
push(helpers.runTest("terminale : mat (0), pat (1/2), victoire (1)", function()
  local uim = FauxUIM.nouveau()
  local ev = EvalSearch.nouveau({
    uimanager = uim,
    tranche = 50,
    profondeur = 4,
    echelle = K,
    coup_vers_brut = brut_valeur
  })
  local r1 = evaluer_etendre(ev, {
    k = 5,
    position = Morpion.nouveau("XXXOO....")
  })
  helpers.assertTrue(r1.terminale, "mat/victoire = terminale")
  helpers.assertEqual(r1.meilleur, nil, "pas de meilleur coup")
  helpers.assertEqual(r1.wp, 0, "camp au trait battu")
  local r2 = evaluer_etendre(ev, {
    k = 5,
    position = Morpion.nouveau("OOO......")
  })
  helpers.assertTrue(r2.terminale)
  helpers.assertEqual(r2.wp, 0, "camp au trait battu")
  local r3 = evaluer_etendre(ev, {
    k = 9,
    position = Morpion.nouveau("XOXXXOOOX")
  })
  helpers.assertEqual(r3.wp, 0, "camp au trait battu")
  local m4 = Morpion.nouveau("XOXXOOOXX")
  if m4:fin() == 0 then
    local r4 = evaluer_etendre(ev, {
      k = 9,
      position = m4
    })
    return helpers.assertEqual(r4.wp, 0.5, "partie nulle")
  end
end))
push(helpers.runTest("non bloquant : le rappel n'arrive qu'après plusieurs tranches", function()
  local uim = FauxUIM.nouveau()
  local ev = EvalSearch.nouveau({
    uimanager = uim,
    tranche = 1,
    profondeur = 12,
    echelle = K,
    coup_vers_brut = function(c)
      return "m" .. tostring(c)
    end
  })
  local rendu = nil
  ev:evaluer({
    k = 0,
    position = Morpion.nouveau(".........")
  }, function(r)
    rendu = r
  end)
  helpers.assertEqual(rendu, nil, "rien pendant l'appel (non bloquant)")
  local planifiees = uim:pending()
  helpers.assertEqual(planifiees, 1, "une tranche est planifiée")
  local etapes = 0
  while not rendu and etapes < 5000 do
    uim:avancer(1)
    etapes = etapes + 1
  end
  helpers.assertTrue(rendu ~= nil, "le rendu finit par arriver")
  helpers.assertTrue(etapes > 1, "plusieurs tranches sont nécessaires (n=" .. tostring(etapes) .. ")")
  helpers.assertTrue(rendu.wp >= 0 and rendu.wp <= 1, "wp dans [0,1]")
  return helpers.assertTrue(rendu.meilleur ~= nil, "meilleur coup non nil")
end))
push(helpers.runTest("annuler! : plus de rappel, plus de tâche planifiée", function()
  local uim = FauxUIM.nouveau()
  local ev = EvalSearch.nouveau({
    uimanager = uim,
    tranche = 1,
    profondeur = 12,
    echelle = K,
    coup_vers_brut = function(c)
      return "m" .. tostring(c)
    end
  })
  local rendu = nil
  ev:evaluer({
    k = 0,
    position = Morpion.nouveau(".........")
  }, function(r)
    rendu = r
  end)
  ev:annuler()
  uim:avancer()
  helpers.assertEqual(rendu, nil, "annulation : aucun rappel")
  local planifiees = uim:pending()
  return helpers.assertEqual(planifiees, 0, "aucune tâche planifiée")
end))
push(helpers.runTest("fermer! est idempotent", function()
  local uim = FauxUIM.nouveau()
  local ev = EvalSearch.nouveau({
    uimanager = uim,
    tranche = 50,
    profondeur = 1,
    echelle = K,
    coup_vers_brut = brut_valeur
  })
  ev:fermer()
  ev:fermer()
  local rendu = evaluer_etendre(ev, {
    k = 0,
    position = Valeurs.nouveau({
      z = 5
    })
  })
  helpers.assertTrue(rendu ~= nil, "une nouvelle évaluation fonctionne")
  return helpers.assertEqual(rendu.meilleur, "z")
end))
local verifier_jeu
verifier_jeu = function(nom, def, lister)
  helpers.assertTrue(def.rejouer({ }), "rejouer() d'une liste vide")
  for _ = 1, 20 do
    local position = def.position_ia()
    helpers.assertEqual(position:fin(), nil, tostring(nom) .. " : partie finie trop tôt")
    local liste = lister(position)
    helpers.assertTrue(#liste > 0, tostring(nom) .. " : aucun coup légal")
    local coup = liste[1 + math.random(#liste) % #liste]
    local code = def.coup_vers_brut(coup, position)
    if code then
      def.appliquer_coup_machine(coup, position)
      local journal = def.coups()
      local attendu = code
      local obtenu = journal[#journal]
      if obtenu ~= attendu then
        return false, tostring(nom) .. " : coup " .. tostring(#journal) .. " : attendu « " .. tostring(attendu) .. " », journal « " .. tostring(obtenu) .. " »"
      end
    else
      def.appliquer_coup_machine(coup, position)
    end
  end
  local journal = def.coups()
  helpers.assertTrue(#journal > 0, tostring(nom) .. " : journal vide")
  helpers.assertTrue(def.rejouer(journal), tostring(nom) .. " : rejeu du journal refusé")
  local replay = def.coups()
  if not (#replay == #journal) then
    return false, tostring(nom) .. " : rejeu : " .. tostring(#replay) .. " coups au lieu de " .. tostring(#journal)
  end
  for i, c in ipairs(journal) do
    if replay[i] ~= c then
      return false, tostring(nom) .. " : rejeu : coup " .. tostring(i) .. " : « " .. tostring(replay[i]) .. " » au lieu de « " .. tostring(c) .. " »"
    end
  end
  return true
end
push(helpers.runTest("Dames 10x10 : coup_vers_brut = journal (20 coups)", function()
  math.randomseed(20261013)
  local Checkers = require("board_games_checkers")
  local def = Checkers.def_dames(10)
  local ok, msg = verifier_jeu("dames 10x10", def, function(p)
    return p:coups()
  end)
  return helpers.assertTrue(ok, msg)
end))
push(helpers.runTest("Checkers 8x8 : coup_vers_brut = journal (20 coups)", function()
  math.randomseed(20261013)
  local Checkers = require("board_games_checkers")
  local def = Checkers.def_dames(8)
  local ok, msg = verifier_jeu("checkers 8x8", def, function(p)
    return p:coups()
  end)
  return helpers.assertTrue(ok, msg)
end))
push(helpers.runTest("Othello : coup_vers_brut = journal (20 coups, passages compris)", function()
  math.randomseed(20261013)
  local def = require("board_games_othello").def
  local ok, msg = verifier_jeu("othello", def, function(p)
    return p:coups()
  end)
  return helpers.assertTrue(ok, msg)
end))
push(helpers.runTest("Latrunculorum : coup_vers_brut = journal (20 coups)", function()
  math.randomseed(20261013)
  local def = require("board_games_latrunculorum").def
  local ok, msg = verifier_jeu("latrunculorum", def, function(p)
    return p:coups()
  end)
  return helpers.assertTrue(ok, msg)
end))
push(helpers.runTest("Rithmomachie : coup_vers_brut = journal (20 coups)", function()
  math.randomseed(20261013)
  local def = require("board_games_rithmomachia").def
  local ok, msg = verifier_jeu("rithmomachie", def, function(p)
    return p:coups_complets()
  end)
  return helpers.assertTrue(ok, msg)
end))
push(helpers.runTest("echelle_analyse : présente, positive, wp(échelle) ≈ 0,73", function()
  local jeux = {
    {
      nom = "dames 10x10",
      def = (require("board_games_checkers")).def_dames(10)
    },
    {
      nom = "checkers 8x8",
      def = (require("board_games_checkers")).def_dames(8)
    },
    {
      nom = "othello",
      def = require("board_games_othello").def
    },
    {
      nom = "latrunculorum",
      def = require("board_games_latrunculorum").def
    },
    {
      nom = "rithmomachie",
      def = require("board_games_rithmomachia").def
    }
  }
  for _index_0 = 1, #jeux do
    local j = jeux[_index_0]
    local k = j.def.echelle_analyse
    helpers.assertTrue(type(k) == "number" and k > 0, tostring(j.nom) .. " : echelle_analyse manquante ou nulle")
    proche(Analyse.wp_depuis_score(k, k), 0.73, tostring(j.nom) .. " : wp(échelle)", 2e-3)
    helpers.assertTrue(type(j.def.coup_vers_brut) == "function", tostring(j.nom) .. " : coup_vers_brut manquant")
  end
end))
if not helpers.report(results) then
  os.exit(1)
end
return print("All tests passed")
