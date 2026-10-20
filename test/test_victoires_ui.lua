local helpers = require("test.helpers")
local V = require("victoires_ui")
local Ai = require("ai_rithmomachia")
local results = { }
local push
push = function(v)
  results[#results + 1] = v
end
local B, N = Ai.BLANC, Ai.NOIR
push(helpers.runTest("config : aucune condition refusée", function()
  local ok, msg = V.valider({ })
  helpers.assertFalse(ok, "une sélection vide doit être refusée")
  return helpers.assertTrue(type(msg) == "string" and #msg > 0, "message attendu")
end))
push(helpers.runTest("config : défauts appliqués et config construite", function()
  local ok, cfg = V.valider({
    bonis = { },
    corpere = nil
  })
  helpers.assertTrue(ok, "bonis seul doit être valide")
  helpers.assertEqual(cfg.bonis.seuil, 100, "seuil par défaut de bonis")
  return helpers.assertTrue(cfg.corpere == nil, "aucune clé parasite")
end))
push(helpers.runTest("config : paramètre numérique invalide refusé", function()
  local ok = V.valider({
    bonis = {
      seuil = 0
    }
  })
  helpers.assertFalse(ok, "seuil 0 doit être refusé")
  local ok2 = V.valider({
    bonis = {
      seuil = 1.5
    }
  })
  helpers.assertFalse(ok2, "seuil non entier refusé")
  local ok3 = V.valider({
    corpore = {
      bidule = 3
    }
  })
  return helpers.assertFalse(ok3, "paramètre inconnu refusé")
end))
push(helpers.runTest("config : géométrie non booléenne refusée", function()
  local ok = V.valider({
    magna = {
      geometrie = "oui"
    }
  })
  return helpers.assertFalse(ok, "geometrie non booléenne refusée")
end))
push(helpers.runTest("config : plusieurs conditions valides", function()
  local cfg = V.construire({
    corpore = {
      seuil = 3
    },
    magna = {
      geometrie = false
    }
  })
  helpers.assertEqual(cfg.corpore.seuil, 3)
  return helpers.assertEqual(cfg.magna.geometrie, false)
end))
push(helpers.runTest("config : aller-retour sélection <-> config", function()
  local cfg = V.construire({
    lite = {
      seuil = 150,
      chiffres = 4
    },
    pyramide = { }
  })
  local sel = V.selection_depuis_config(cfg)
  helpers.assertEqual(V.compter(sel), 2, "deux conditions")
  return helpers.assertEqual(sel.pyramide.seuil, nil, "pyramide sans paramètre")
end))
push(helpers.runTest("config : décrire mentionne libellés et paramètres", function()
  local lignes = V.decrire({
    bonis = {
      seuil = 100
    },
    magna = {
      geometrie = false
    }
  })
  local txt = table.concat(lignes, "|")
  helpers.assertTrue(txt:find("bonis", 1, true), "libellé bonis attendu")
  helpers.assertTrue(txt:find("Seuil 100", 1, true), "seuil attendu")
  return helpers.assertTrue(txt:find("sans géométrie", 1, true), "géométrie attendue")
end))
push(helpers.runTest("config : défaut = bonis 100", function()
  local d = V.defaut()
  return helpers.assertEqual(d.bonis.seuil, 100)
end))
push(helpers.runTest("tap : conversion écran -> case et hors plateau", function()
  local c = V.case_depuis_tap(25, 25, 50)
  helpers.assertEqual(tostring(c[1]) .. "," .. tostring(c[2]), "1,1", "première case")
  local c2 = V.case_depuis_tap(125, 25, 50)
  helpers.assertEqual(tostring(c2[1]) .. "," .. tostring(c2[2]), "3,1", "troisième colonne")
  helpers.assertTrue(V.case_depuis_tap(25, 25, 0) == nil, "u nul -> nil")
  return helpers.assertTrue(V.case_depuis_tap(8 * 50 + 10, 25, 50) == nil, "hors largeur -> nil")
end))
push(helpers.runTest("réintroduction : destinations par pièce de réserve", function()
  local ai = Ai.vide()
  ai:donner_reserve(B, "rond", 5)
  ai.trait = B
  local map = V.retours_par_piece(ai)
  local n = 0
  for _ in pairs(map) do
    n = n + 1
  end
  helpers.assertEqual(n, 1, "une pièce de réserve")
  for entry, lst in pairs(map) do
    helpers.assertTrue(#lst > 0, "des destinations de retour")
    for _index_0 = 1, #lst do
      local d = lst[_index_0]
      helpers.assertTrue(d.y <= 8, "retour blanc dans sa moitié")
    end
  end
end))
push(helpers.runTest("état : trait, réserves, config ; et fin de partie", function()
  local ai = Ai.vide()
  ai:placer("rond", B, 5, 3, 3)
  ai:placer("rond", N, 5, 5, 5)
  ai.trait = B
  ai.victoires = {
    bonis = {
      seuil = 5
    }
  }
  local txt = V.texte_etat(ai, {
    victoires = ai.victoires
  })
  helpers.assertTrue(txt:find("Trait aux Blancs", 1, true), "trait attendu")
  helpers.assertTrue(txt:find("bonis", 1, true), "config rappelée")
  local c = nil
  local _list_0 = ai:coups()
  for _index_0 = 1, #_list_0 do
    local cand = _list_0[_index_0]
    if cand.type == "mouvement" and cand.depart[1] == 3 and cand.depart[2] == 3 and cand.arrivee[1] == 4 and cand.arrivee[2] == 4 and #cand.victimes > 0 then
      c = cand
    end
  end
  helpers.assertTrue(c, "coup de capture vers (4,4) attendu")
  helpers.assertTrue(ai:vainqueur() == nil, "pas encore de vainqueur avant le coup")
  ai:jouer(c)
  local txt2 = V.texte_etat(ai, {
    victoires = ai.victoires
  })
  helpers.assertTrue(txt2:find("Victoire des Blancs", 1, true), "fin affichée")
  return helpers.assertTrue(txt2:find("bonis", 1, true), "raison affichée")
end))
push(helpers.runTest("état : réserve = nombres de pièces (jamais table/nil)", function()
  local ai = Ai.vide()
  ai:donner_reserve(B, "rond", 5)
  ai:donner_reserve(B, "carre", 9)
  ai:donner_reserve(N, "triangle", 16)
  ai.trait = B
  ai.victoires = {
    bonis = {
      seuil = 100
    }
  }
  local txt = V.texte_etat(ai, {
    victoires = ai.victoires
  })
  helpers.assertTrue(txt:find("Réserve : 2 blanc(s), 1 noir(s).", 1, true), "nombres attendus (obtenu : " .. tostring(txt:match('Réserve : [^\n]*')) .. ")")
  helpers.assertFalse(txt:find("table:", 1, true), "aucune adresse de table")
  return helpers.assertFalse(txt:find("nil", 1, true), "aucun nil")
end))
push(helpers.runTest("étiquette pièce : forme et valeur", function()
  local ai = Ai.vide()
  ai:placer("carre", B, 25, 4, 4)
  ai:placer_pyramide(N, 5, 5, {
    {
      forme = "rond",
      valeur = 4
    },
    {
      forme = "carre",
      valeur = 9
    }
  })
  helpers.assertEqual(V.etiquette_piece(ai:piece(4, 4)), "C25")
  return helpers.assertEqual(V.etiquette_piece(ai:piece(5, 5)), "P{R4+C9}")
end))
if not helpers.report(results) then
  os.exit(1)
end
return print("All tests passed")
