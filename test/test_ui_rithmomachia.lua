local helpers = require("test.helpers")
local V = require("victoires_ui")
local Moteur = require("ai_rithmomachia")
local results = { }
local push
push = function(v)
  results[#results + 1] = v
end
local B, N = Moteur.BLANC, Moteur.NOIR
push(helpers.runTest("interface pure : sélection -> destination -> capture", function()
  local ai = Moteur.vide()
  ai:placer("rond", B, 5, 4, 4)
  ai:placer("rond", N, 5, 4, 6)
  ai.trait = B
  helpers.assertTrue(V.piece_du_trait(ai, 4, 4), "la pièce blanche est bien au trait")
  local dests = V.destinations(ai, 4, 4)
  local coup = V.conseil_destination(dests, 5, 5)
  helpers.assertTrue(coup and coup.type == "mouvement", "coup unique conseillé")
  helpers.assertEqual(#coup.victimes, 1, "une victime attendue")
  ai:jouer(coup)
  helpers.assertFalse(ai:piece(4, 6), "la victime a été retirée")
  return helpers.assertEqual(#ai.reserve[B], 1, "la victime entre en réserve")
end))
push(helpers.runTest("interface pure : réintroduction depuis la réserve", function()
  local ai = Moteur.vide()
  ai:donner_reserve(B, "rond", 5)
  ai.trait = B
  local map = V.retours_par_piece(ai)
  local entry, dests = nil, nil
  for e, lst in pairs(map) do
    entry, dests = e, lst
  end
  helpers.assertTrue(entry, "une pièce de réserve")
  local d = dests[1]
  ai:jouer(d.coup)
  local p = ai:piece(d.x, d.y)
  helpers.assertTrue(p and p.couleur == B, "pièce réintroduite à la couleur du joueur")
  return helpers.assertEqual(#ai.reserve[B], 0, "la réserve se vide")
end))
push(helpers.runTest("interface pure : destination ambiguë -> liste de choix", function()
  local ai = Moteur.vide()
  ai:placer_pyramide(B, 3, 3, {
    {
      forme = "rond",
      valeur = 16
    },
    {
      forme = "rond",
      valeur = 52
    }
  })
  ai:placer_pyramide(N, 5, 5, {
    {
      forme = "rond",
      valeur = 16
    },
    {
      forme = "carre",
      valeur = 36
    }
  })
  ai.trait = B
  local dests = V.destinations(ai, 3, 3)
  local res = V.conseil_destination(dests, 4, 4)
  helpers.assertTrue(res and res.choix, "plusieurs coups -> choix")
  helpers.assertEqual(#res.choix, 2, "bloc et étage")
  ai:jouer(res.choix[1])
  return helpers.assertTrue(ai:piece(5, 5) or ai:piece(4, 4), "un des coups s'applique")
end))
push(helpers.runTest("interface pure : état sérialisé après coup", function()
  local ai = Moteur.vide()
  ai:placer("rond", B, 5, 4, 4)
  ai:placer("rond", N, 5, 4, 12)
  ai:placer("rond", N, 3, 8, 14)
  ai.trait = B
  local dests = V.destinations(ai, 4, 4)
  ai:jouer(V.conseil_destination(dests, 3, 3))
  local b = Moteur.importer(ai:exporter())
  local txt = V.texte_etat(b, {
    victoires = ai.victoires
  })
  helpers.assertTrue(txt:find("Trait aux Noirs", 1, true), "trait noir après le coup")
  return helpers.assertTrue(txt:find("Réserve", 1, true), "réserve affichée")
end))
push(helpers.runTest("interface : require avec faux KOReader résout Plateau + def", function()
  require("test.faux_koreader")
  local ok, mod = pcall(require, "board_games_rithmomachia")
  if not ok then
    error("require board_games_rithmomachia a échoué : " .. tostring(mod))
  end
  helpers.assertTrue(type(mod) == "table" and mod.Plateau ~= nil, "Plateau exporté")
  helpers.assertTrue(type(mod.def) == "table", "def exporté")
  helpers.assertEqual(mod.def.nom, "rithmomachia", "nom du jeu")
  helpers.assertEqual(mod.def.colonnes, 8, "8 colonnes")
  return helpers.assertEqual(mod.def.lignes, 16, "16 lignes")
end))
push(helpers.runTest("interface : contrat du journal (coups / rejouer / noter_dernier)", function()
  local mod = require("board_games_rithmomachia")
  local def = mod.def
  local _list_0 = {
    "coups",
    "rejouer",
    "noter_dernier"
  }
  for _index_0 = 1, #_list_0 do
    local nom = _list_0[_index_0]
    helpers.assertEqual(type(def[nom]), "function", "def." .. tostring(nom) .. " présent")
  end
  mod.S.journal = { }
  mod.S.coups_joues = 0
  helpers.assertEqual(#def.coups(), 0, "journal vide")
  helpers.assertEqual(def.noter_dernier(), nil, "aucun dernier coup")
  helpers.assertEqual(#def.coups(), 0, "coups! renvoie une copie, ne modifie rien")
  helpers.assertFalse(def.orientation({
    machine = false,
    joueur = 1
  }, "deux joueurs : plateau non retourne"))
  helpers.assertFalse(def.orientation({
    machine = true,
    joueur = 2
  }, "humain noir : plateau non retourne"))
  return helpers.assertTrue(def.orientation({
    machine = true,
    joueur = 1
  }, "humain blanc : plateau retourne"))
end))
push(helpers.runTest("rappel : appelé en fonction simple, l'argument est reçu", function()
  local fige = {
    vue = false,
    dernier = nil
  }
  local cb
  cb = function(cfg)
    fige.vue = true
    fige.dernier = cfg
  end
  local cfg = {
    machine = true,
    joueur = 2
  }
  cb(cfg)
  helpers.assertTrue(fige.vue, "le callback a été appelé")
  return helpers.assertEqual(fige.dernier, cfg, "l'unique argument est transmis")
end))
push(helpers.runTest("interface : callbacks en ->, avant_dialogue défini", function()
  local f = io.open("board_games_rithmomachia.moon", "r")
  helpers.assertTrue(f, "fichier d'interface présent dans le worktree")
  local src = f:read("*a")
  f:close()
  helpers.assertFalse(src:find("callback: =>", 1, true), "callback: => interdit dans les options")
  helpers.assertTrue(src:find("callback: ->", 1, true), "callbacks en fermeture -> attendus")
  helpers.assertFalse(src:find("rappel: (cfg) =>", 1, true), "rappel: (cfg) => interdit")
  helpers.assertTrue(src:find("avant_dialogue: (ouvrir) ->", 1, true), "avant_dialogue défini (conditions avant le dialogue)")
  helpers.assertTrue(src:find("BasePlateau.etendre def", 1, true), "adopte la base bg_plateau")
  return helpers.assertEqual(src:find("class ", 1, true), nil, "aucun mot-cle class (module KOReader)")
end))
if not helpers.report(results) then
  os.exit(1)
end
return print("All tests passed")
