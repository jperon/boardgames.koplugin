local helpers = require("test.helpers")
local faux = require("test.faux_koreader")
local Latrunculorum = require("ai_latrunculorum")
local D = require("bg_disposition").Disposition
local Ui = require("board_games_latrunculorum")
local Logique = Ui.Logique
local couleur_pion = Ui.couleur_pion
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
  helpers.assertEqual(je[2], 1, "(1,1) non retourné y")
  local dr, dc = Logique.vers_jeu(1, 1, true), Logique.vers_ecran(1, 1, true)
  helpers.assertEqual(dr[1], 1, "colonne conservée en vue retournée")
  helpers.assertEqual(dr[2], 8, "ligne inversée en vue retournée")
  helpers.assertEqual(dc[1], 1, "colonne conservée au dessin")
  helpers.assertEqual(dc[2], 8, "ligne inversée au dessin")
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
push(helpers.runTest("ui latrunculorum : couleur_pion (blanc/noir, jour/nuit)", function()
  local bj = couleur_pion(1, false)
  helpers.assertEqual(bj.remplissage, "blanc", "pion blanc : disque blanc")
  helpers.assertEqual(bj.contour, "noir", "pion blanc : contour noir")
  local nj = couleur_pion(2, false)
  helpers.assertEqual(nj.remplissage, "noir", "pion noir : disque noir")
  helpers.assertEqual(nj.contour, "blanc", "pion noir : contour blanc")
  local bn = couleur_pion(1, true)
  helpers.assertEqual(bn.remplissage, "noir", "mode nuit : blanc inversé en noir littéral")
  helpers.assertEqual(bn.contour, "blanc", "mode nuit : contour inversé")
  local nn = couleur_pion(2, true)
  helpers.assertEqual(nn.remplissage, "blanc", "mode nuit : noir inversé en blanc littéral")
  return helpers.assertEqual(nn.contour, "noir", "mode nuit : contour noir littéral")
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
push(helpers.runTest("ui latrunculorum : disposition 8x8 + barre de 5 boutons dans l'écran", function()
  local d = D.calculer({
    ecran_w = 800,
    ecran_h = 1100,
    colonnes = 8,
    lignes = 8,
    nb_boutons = 5,
    taille_min_icone = 40,
    marge = 8
  })
  helpers.assertTrue(d.plateau.u > 0, "taille de case positive")
  helpers.assertEqual(d.plateau.w, d.plateau.h, "plateau carré 8x8")
  helpers.assertTrue(d.plateau.x >= 0 and d.plateau.y >= 0, "plateau dans l'écran")
  helpers.assertTrue(d.plateau.x + d.plateau.w <= 800, "plateau dans la largeur")
  helpers.assertTrue(d.plateau.y + d.plateau.h <= 1100, "plateau dans la hauteur")
  helpers.assertTrue(d.barre and d.barre.icone >= 40, "icônes >= taille minimale")
  for i = 1, 5 do
    local r = D.bouton_rect(d, i)
    helpers.assertTrue(r.x >= 0 and r.x + r.w <= 800, "bouton " .. tostring(i) .. " dans l'écran (x)")
    helpers.assertTrue(r.y >= 0 and r.y + r.h <= 1100, "bouton " .. tostring(i) .. " dans l'écran (y)")
  end
  local d2 = D.calculer({
    ecran_w = 1100,
    ecran_h = 800,
    colonnes = 8,
    lignes = 8,
    nb_boutons = 5,
    taille_min_icone = 40,
    marge = 8
  })
  for i = 1, 5 do
    local r = D.bouton_rect(d2, i)
    helpers.assertTrue(r.x >= 0 and r.x + r.w <= 1100, "bouton " .. tostring(i) .. " paysage (x)")
    helpers.assertTrue(r.y >= 0 and r.y + r.h <= 800, "bouton " .. tostring(i) .. " paysage (y)")
  end
end))
push(helpers.runTest("def.latrunculorum : action_extra Terminer clôt la chaîne", function()
  local def = Ui.def
  local j = Latrunculorum.nouveau()
  j.phase = 2
  j.pp = {
    20,
    20
  }
  local _list_0 = {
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
  }
  for _index_0 = 1, #_list_0 do
    local s = _list_0[_index_0]
    j.b[idx(s[1], s[2])] = s[3]
  end
  j.trait = 1
  j:recalculer_hachage()
  helpers.assertTrue(def.importer(j:exporter()), "état phase 2 importé")
  helpers.assertFalse(def.extra_actif("Terminer"), "Terminer inactif sans sélection")
  def.tap(1, 1)
  def.tap(3, 1)
  helpers.assertTrue(def.extra_actif("Terminer"), "Terminer actif en cours d'enchaînement")
  local base_faux = {
    jouer_humain = function(_, fn)
      return fn()
    end
  }
  def.action_extra("Terminer", base_faux)
  helpers.assertEqual(def.coups_joues(), 1, "le coup de chaîne est joué")
  return helpers.assertFalse(def.extra_actif("Terminer"), "Terminer inactif après coup")
end))
push(helpers.runTest("def.latrunculorum : un pion blanc se dessine blanc (anneau, pas disque noir)", function()
  local def = Ui.def
  local Blitbuffer = require("ffi/blitbuffer")
  local cercles = { }
  local bb_faux = {
    fill = (function() end),
    paintRect = (function() end),
    paintCircle = function(_, cx, cy, r, color, w)
      cercles[#cercles + 1] = {
        cx = cx,
        cy = cy,
        r = r,
        color = color,
        w = w
      }
    end
  }
  local j = Latrunculorum.nouveau()
  j:jouer({
    type = "placement",
    x = 1,
    y = 1
  })
  def.importer(j:exporter())
  local u = 100
  def.dessiner(bb_faux, u, {
    nuit = false,
    orientation = false,
    u = u
  })
  local cx, cy, r = 50, 50, 34
  local plein_blanc = nil
  local anneau_noir = nil
  for _index_0 = 1, #cercles do
    local c = cercles[_index_0]
    if c.cx == cx and c.cy == cy and c.r == r then
      if c.color == Blitbuffer.COLOR_WHITE and c.w == nil then
        plein_blanc = c
      end
      if c.color == Blitbuffer.COLOR_BLACK and c.w and c.w > 0 then
        anneau_noir = c
      end
    end
  end
  helpers.assertTrue(plein_blanc, "disque blanc plein présent")
  return helpers.assertTrue(anneau_noir, "contour noir dessiné en ANNEAU (w > 0), pas en disque plein")
end))
if not helpers.report(results) then
  os.exit(1)
end
return print("All tests passed")
