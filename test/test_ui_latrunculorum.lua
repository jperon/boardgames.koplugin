local helpers = require("test.helpers")
local Latrunculorum = require("ai_latrunculorum")
local stub
stub = function(nom)
  package.preload[nom] = function()
    if nom == "gettext" then
      return function(s)
        return s
      end
    end
    if nom == "device" then
      return {
        screen = {
          getWidth = (function()
            return 800
          end),
          getHeight = (function()
            return 600
          end)
        }
      }
    end
    return {
      extend = function(t)
        return t
      end
    }
  end
end
stub("ffi/blitbuffer")
stub("device")
stub("ui/font")
stub("ui/widget/container/framecontainer")
stub("ui/geometry")
stub("ui/gesturerange")
stub("ui/widget/imagewidget")
stub("ui/widget/container/inputcontainer")
stub("ui/size")
stub("ui/widget/textboxwidget")
stub("ui/uimanager")
stub("ui/widget/verticalgroup")
stub("ui/widget/horizontalgroup")
stub("ui/widget/container/widgetcontainer")
stub("ui/widget/container/topcontainer")
stub("ui/widget/container/centercontainer")
stub("ui/widget/button")
stub("gettext")
local Ui = require("board_games_latrunculorum")
local Logique = Ui.Logique
assert(Logique, "Logique non exporté")
local Adversaire = require("adversaire")
local FauxUIManager = require("test.faux_uimanager")
local results = { }
local push
push = function(v)
  results[#results + 1] = v
end
local idx
idx = function(x, y)
  return (y - 1) * 8 + x
end
local construire
construire = function(specs, trait, opts)
  local j = Latrunculorum.nouveau(opts)
  j.phase = 2
  j.pp = {
    20,
    20
  }
  for _index_0 = 1, #specs do
    local s = specs[_index_0]
    j.b[idx(s[1], s[2])] = s[3]
  end
  j.trait = trait
  j:recalculer_hachage()
  return {
    jeu = j,
    depart = nil,
    chemin = { }
  }
end
local dans
dans = function(liste, x, y)
  for _index_0 = 1, #liste do
    local d = liste[_index_0]
    if d[1] == x and d[2] == y then
      return true
    end
  end
  return false
end
push(helpers.runTest("ui latrunculorum : placement en phase 1 (Logique.tap)", function()
  local etat = Logique.nouvelle()
  local j = etat.jeu
  helpers.assertEqual(j.phase, 1, "phase 1 au départ")
  local r = Logique.tap(etat, 1, 1)
  helpers.assertTrue(r.joue, "posé en (1,1)")
  helpers.assertEqual(j.b[idx(1, 1)], 1, "pièce blanche en (1,1)")
  helpers.assertEqual(j.trait, 2, "au tour des noirs")
  local r2 = Logique.tap(etat, 1, 1)
  helpers.assertFalse(r2.joue, "pose refusée sur case occupée")
  return helpers.assertTrue(r2.message ~= nil, "message de refus")
end))
push(helpers.runTest("ui latrunculorum : sélection + destinations + simple", function()
  local etat = construire({
    {
      1,
      1,
      1
    },
    {
      7,
      7,
      1
    },
    {
      1,
      8,
      2
    },
    {
      8,
      1,
      2
    },
    {
      8,
      8,
      2
    }
  }, 1)
  local r = Logique.tap(etat, 1, 1)
  helpers.assertFalse(r.joue, "selection ne joue pas")
  helpers.assertTrue(etat.depart ~= nil, "pièce sélectionnée")
  local dests = Logique.destinations(etat)
  helpers.assertTrue(dans(dests, 2, 1), "dest (2,1) présent (simple 1,1->2,1)")
  helpers.assertTrue(dans(dests, 1, 1) == false, "pas la case de départ")
  local r2 = Logique.tap(etat, 2, 1)
  helpers.assertTrue(r2.joue, "simple joué")
  helpers.assertEqual(etat.jeu.b[idx(2, 1)], 1, "pièce déplacée en (2,1)")
  return helpers.assertEqual(etat.jeu.trait, 2, "tour passé")
end))
push(helpers.runTest("ui latrunculorum : enchaînement de sauts (avancer puis jouer)", function()
  local etat = construire({
    {
      1,
      1,
      1
    },
    {
      7,
      7,
      1
    },
    {
      2,
      1,
      2
    },
    {
      4,
      1,
      2
    },
    {
      8,
      8,
      2
    }
  }, 1)
  Logique.tap(etat, 1, 1)
  local dests = Logique.destinations(etat)
  helpers.assertTrue(dans(dests, 3, 1), "premier saut (3,1) proposé")
  local r = Logique.tap(etat, 3, 1)
  helpers.assertFalse(r.joue, "pas joué : enchaînement en cours")
  helpers.assertEqual(#etat.chemin, 1, "premier pas mémorisé")
  local dests2 = Logique.destinations(etat)
  helpers.assertTrue(dans(dests2, 5, 1), "sauts suivants proposés depuis (3,1)")
  local r2 = Logique.tap(etat, 5, 1)
  helpers.assertTrue(r2.joue, "fin de chaîne : coup joué")
  helpers.assertEqual(etat.jeu.b[idx(2, 1)], 4, "noir (2,1) marqué (4)")
  helpers.assertEqual(etat.jeu.b[idx(4, 1)], 4, "noir (4,1) marqué (4)")
  helpers.assertEqual(etat.jeu.b[idx(5, 1)], 1, "blanc (5,1)")
  return helpers.assertEqual(etat.depart, nil, "sélection réinitialisée")
end))
push(helpers.runTest("ui latrunculorum : Terminer joue le préfixe de chaîne", function()
  local etat = construire({
    {
      1,
      1,
      1
    },
    {
      7,
      7,
      1
    },
    {
      2,
      1,
      2
    },
    {
      4,
      1,
      2
    },
    {
      8,
      8,
      2
    }
  }, 1)
  Logique.tap(etat, 1, 1)
  Logique.tap(etat, 3, 1)
  helpers.assertTrue(Logique.continuable(etat, "chaîne contrinuable"))
  local r = Logique.terminer(etat)
  helpers.assertTrue(r.joue, "Terminer joue")
  helpers.assertEqual(etat.jeu.trait, 2, "tour passé après Terminer")
  helpers.assertEqual(etat.jeu.b[idx(2, 1)], 4, "(2,1) marqué, chaîne arrêtée là")
  return helpers.assertEqual(etat.jeu.b[idx(4, 1)], 2, "(4,1) noir intact (non sauté)")
end))
push(helpers.runTest("ui latrunculorum : capture forcée (destinations = sauts seuls)", function()
  local etat = construire({
    {
      1,
      1,
      1
    },
    {
      7,
      7,
      1
    },
    {
      2,
      1,
      2
    },
    {
      8,
      8,
      2
    }
  }, 1)
  Logique.tap(etat, 7, 7)
  local dests = Logique.destinations(etat)
  helpers.assertEqual(#dests, 0, "pièce sans saut capturant : aucune destination")
  etat.depart, etat.chemin = nil, { }
  Logique.tap(etat, 1, 1)
  local dests2 = Logique.destinations(etat)
  helpers.assertEqual(#dests2, 1, "un seul saut capturant proposé")
  return helpers.assertTrue(dans(dests2, 3, 1), "le saut (3,1) capture (2,1)")
end))
push(helpers.runTest("ui latrunculorum : retrait différé visible (Retirez vos pièces)", function()
  local etat = construire({
    {
      1,
      1,
      1
    },
    {
      7,
      7,
      1
    },
    {
      6,
      6,
      1
    },
    {
      2,
      1,
      2
    },
    {
      8,
      8,
      2
    },
    {
      7,
      2,
      2
    },
    {
      3,
      3,
      2
    }
  }, 1)
  local coups = etat.jeu:coups()
  etat.jeu:jouer(coups[1])
  local txt = Logique.etat_texte(etat)
  helpers.assertTrue(txt:find("Retirez vos pièces"), "message de retrait présent : " .. tostring(txt))
  helpers.assertEqual(etat.jeu.b[idx(2, 1)], 4, "marque restée sur le plateau")
  local j2 = etat.jeu
  local prochain
  do
    local _accum_0 = { }
    local _len_0 = 1
    local _list_0 = j2:coups()
    for _index_0 = 1, #_list_0 do
      local c = _list_0[_index_0]
      if c.type == "tour" then
        _accum_0[_len_0] = c
        _len_0 = _len_0 + 1
      end
    end
    prochain = _accum_0
  end
  j2:jouer(prochain[1])
  return helpers.assertEqual(j2.b[idx(2, 1)], 0, "marque retirée par le coup du trait")
end))
push(helpers.runTest("ui latrunculorum : message de fin (vainqueur + raison)", function()
  local etat = construire({
    {
      1,
      1,
      1
    },
    {
      1,
      2,
      1
    },
    {
      8,
      8,
      2
    }
  }, 1)
  local txt = Logique.etat_texte(etat)
  helpers.assertTrue(txt:find("blancs gagnent"), "vainqueur blancs : " .. tostring(txt))
  helpers.assertTrue(txt:find("une seule piece"), "raison présente : " .. tostring(txt))
  local etat2 = construire({
    {
      1,
      1,
      1
    },
    {
      8,
      1,
      1
    },
    {
      1,
      8,
      2
    },
    {
      8,
      8,
      2
    }
  }, 1, {
    nul_apres = 2
  })
  return helpers.assertEqual(etat2.jeu:fin(), nil, "pas encore fin")
end))
push(helpers.runTest("ui latrunculorum : retournement du plateau (vers_jeu/vers_ecran)", function()
  local je, ec = Logique.vers_jeu(1, 1, false), Logique.vers_ecran(1, 1, false)
  helpers.assertEqual(je[1], 1, "(1,1) non retourné")
  local dr, dc = Logique.vers_jeu(1, 1, true), Logique.vers_ecran(1, 1, true)
  helpers.assertEqual(dr[1], 8, "case écran (1,1) -> moteur (8,8)")
  helpers.assertEqual(dr[2], 8, "case écran (1,1) -> moteur (8,8) y")
  helpers.assertEqual(dc[1], 8, "moteur (1,1) -> écran (8,8)")
  for x = 1, 8 do
    for y = 1, 8 do
      local sx, sy
      do
        local _obj_0 = Logique.vers_ecran(x, y, true)
        sx, sy = _obj_0[1], _obj_0[2]
      end
      local jx, jy
      do
        local _obj_0 = Logique.vers_jeu(sx, sy, true)
        jx, jy = _obj_0[1], _obj_0[2]
      end
      helpers.assertEqual(jx, x, "aller-retour x (" .. tostring(x) .. "," .. tostring(y) .. ")")
      helpers.assertEqual(jy, y, "aller-retour y (" .. tostring(x) .. "," .. tostring(y) .. ")")
    end
  end
end))
local cle_coup
cle_coup = function(c)
  local parts = {
    tostring(c.depart[1]) .. "," .. tostring(c.depart[2]) .. ":" .. tostring(c.type)
  }
  local _list_0 = c.chemin
  for _index_0 = 1, #_list_0 do
    local s = _list_0[_index_0]
    parts[#parts + 1] = tostring(s[1]) .. "," .. tostring(s[2])
  end
  return table.concat(parts, ">")
end
push(helpers.runTest("ui latrunculorum : machine, coup renvoyé appliqué par jeu\\jouer", function()
  math.randomseed(20261012)
  local etat = construire({
    {
      1,
      1,
      1
    },
    {
      7,
      7,
      1
    },
    {
      6,
      6,
      1
    },
    {
      2,
      1,
      2
    },
    {
      8,
      8,
      2
    },
    {
      7,
      2,
      2
    },
    {
      3,
      3,
      2
    }
  }, 1)
  local jeu = etat.jeu
  local uim = FauxUIManager.new()
  local adv = Adversaire.nouveau({
    niveau = 1,
    uim = uim
  })
  local coup = nil
  adv:reflechir(jeu, function(c)
    coup = c
  end)
  uim:avancer()
  helpers.assertTrue(coup ~= nil, "la machine a rendu un coup")
  local legal = false
  local _list_0 = jeu:coups()
  for _index_0 = 1, #_list_0 do
    local c = _list_0[_index_0]
    if cle_coup(c) == cle_coup(coup) then
      legal = true
    end
  end
  helpers.assertTrue(legal, "coup machine légal")
  local trait = jeu.trait
  jeu:jouer(coup)
  helpers.assertEqual(jeu.trait, 3 - trait, "trait basculé après le coup machine")
  return adv:fermer()
end))
push(helpers.runTest("ui latrunculorum : largeur_panneau (marges symétriques)", function()
  helpers.assertEqual(Logique.largeur_panneau(800, 15), 770, "800 - 2*15")
  return helpers.assertEqual(Logique.largeur_panneau(600, 10), 580, "600 - 2*10")
end))
push(helpers.runTest("ui latrunculorum : grouper_boutons (une seule rangée)", function()
  local rangees = Logique.grouper_boutons({
    200,
    102,
    26
  }, 770, 15)
  helpers.assertEqual(#rangees, 1, "tout tient sur une rangée")
  helpers.assertEqual(rangees[1][1], 1)
  return helpers.assertEqual(rangees[1][3], 3)
end))
push(helpers.runTest("ui latrunculorum : grouper_boutons (retours à la ligne)", function()
  local rangees = Logique.grouper_boutons({
    500,
    500,
    26
  }, 770, 15)
  helpers.assertEqual(#rangees, 2, "deux rangées nécessaires")
  helpers.assertEqual(#rangees[1], 1, "500 trop large : seul")
  return helpers.assertEqual(#rangees[2], 2, "500 + 26 tient avec 15 d'espacement")
end))
push(helpers.runTest("ui latrunculorum : plan_zone_basse, tout tient dans l'écran", function()
  local plan = Logique.plan_zone_basse(800, 15, {
    102,
    200,
    26
  }, 15)
  helpers.assertEqual(plan.dispo, 770, "largeur disponible")
  helpers.assertTrue(plan.tient, "aucune largeur de rangée ne dépasse l'écran")
  local _list_0 = plan.rangees
  for _index_0 = 1, #_list_0 do
    local w = _list_0[_index_0]
    helpers.assertTrue(w <= 800, "rangée " .. tostring(w) .. " <= 800")
  end
  return helpers.assertEqual(#plan.groupes, 1, "un seul groupe")
end))
push(helpers.runTest("ui latrunculorum : plan_zone_basse, pas de débordement même serré", function()
  for grande = 100, 780, 40 do
    local plan = Logique.plan_zone_basse(800, 15, {
      grande,
      grande
    }, 15)
    local _list_0 = plan.rangees
    for _index_0 = 1, #_list_0 do
      local w = _list_0[_index_0]
      helpers.assertTrue(w <= 800, "rangée " .. tostring(w) .. " <= 800 (grande=" .. tostring(grande) .. ")")
    end
  end
end))
if not helpers.report(results) then
  os.exit(1)
end
return print("All tests passed")
