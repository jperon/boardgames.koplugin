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
local floor = math.floor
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
push(helpers.runTest("ui latrunculorum : sélection + pas simple joué au tap", function()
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
  helpers.assertTrue(r2.joue, "simple joué au tap")
  helpers.assertEqual(etat.jeu.b[idx(2, 1)], 1, "pièce déplacée en (2,1)")
  helpers.assertEqual(etat.jeu.trait, 2, "tour passé")
  return helpers.assertEqual(etat.depart, nil, "sélection réinitialisée")
end))
push(helpers.runTest("ui latrunculorum : désélection et changement de pièce", function()
  local etat = construire({
    {
      1,
      1,
      1
    },
    {
      5,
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
  Logique.tap(etat, 1, 1)
  local r = Logique.tap(etat, 1, 1)
  helpers.assertFalse(r.joue, "désélection ne joue pas")
  helpers.assertEqual(etat.depart, nil, "sélection effacée")
  Logique.tap(etat, 1, 1)
  Logique.tap(etat, 5, 1)
  helpers.assertEqual(etat.depart[1], 5, "sélection déplacée sur (5,1)")
  return helpers.assertEqual(etat.jeu.b[idx(1, 1)], 1, "aucun coup joué par la sélection")
end))
push(helpers.runTest("ui latrunculorum : saut simple par-dessus une pièce amie", function()
  local etat = construire({
    {
      1,
      1,
      1
    },
    {
      2,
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
  Logique.tap(etat, 1, 1)
  local dests = Logique.destinations(etat)
  helpers.assertTrue(dans(dests, 3, 1), "saut (1,1)->(3,1) proposé")
  local r = Logique.tap(etat, 3, 1)
  helpers.assertTrue(r.joue, "saut joué immédiatement au tap")
  helpers.assertEqual(etat.jeu.b[idx(1, 1)], 0, "case de départ libérée")
  helpers.assertEqual(etat.jeu.b[idx(3, 1)], 1, "pièce en (3,1)")
  helpers.assertEqual(etat.jeu.b[idx(2, 1)], 1, "pièce sauteuse INTACTE (le saut ne capture pas)")
  helpers.assertEqual(etat.jeu.trait, 2, "tour passé")
  return helpers.assertEqual(etat.depart, nil, "sélection réinitialisée")
end))
push(helpers.runTest("ui latrunculorum : sauts refusés avec message", function()
  local ea = construire({
    {
      1,
      1,
      1
    },
    {
      2,
      1,
      2
    },
    {
      7,
      7,
      1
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
  Logique.tap(ea, 1, 1)
  helpers.assertFalse(dans(Logique.destinations(ea), 3, 1), "pas de saut au-dessus d'un adversaire")
  local ra = Logique.tap(ea, 3, 1)
  helpers.assertFalse(ra.joue, "saut sur adversaire refusé")
  helpers.assertTrue((ra.message:find("par%-dessus UNE de ses propres pièces")) ~= nil, "message de saut refusé : " .. tostring(ra.message))
  local eb = construire({
    {
      1,
      1,
      1
    },
    {
      2,
      1,
      1
    },
    {
      3,
      1,
      2
    },
    {
      7,
      7,
      1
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
  Logique.tap(eb, 1, 1)
  helpers.assertTrue(dans(Logique.destinations(eb), 3, 1) == false, "(3,1) occupée : pas une destination")
  local rb = Logique.tap(eb, 3, 1)
  helpers.assertFalse(rb.joue, "arrivée occupée : coup refusé")
  helpers.assertTrue((rb.message:find("case libre voisine")) ~= nil, "message case occupée : " .. tostring(rb.message))
  local ec = construire({
    {
      1,
      1,
      1
    },
    {
      2,
      1,
      1
    },
    {
      3,
      1,
      1
    },
    {
      7,
      7,
      1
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
  Logique.tap(ec, 1, 1)
  helpers.assertFalse(dans(Logique.destinations(ec), 4, 1), "jamais deux pièces à la suite")
  local rc = Logique.tap(ec, 4, 1)
  helpers.assertFalse(rc.joue, "saut au-delà de deux pièces refusé")
  helpers.assertTrue(rc.message == "Destination invalide." or rc.message ~= nil, "message de destination invalide")
  return helpers.assertEqual(ec.jeu.b[idx(1, 1)], 1, "aucun coup joué")
end))
push(helpers.runTest("ui latrunculorum : pièce marquée non sélectionnable", function()
  local etat = construire({
    {
      2,
      3,
      2
    },
    {
      4,
      3,
      2
    },
    {
      3,
      3,
      3
    },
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
      8,
      8,
      1
    },
    {
      7,
      8,
      2
    },
    {
      7,
      7,
      2
    }
  }, 1)
  local r = Logique.tap(etat, 3, 3)
  helpers.assertFalse(r.joue, "pièce marquée : rien joué")
  helpers.assertEqual(etat.depart, nil, "pas de sélection")
  return helpers.assertTrue((r.message:find("capturée")) ~= nil, "message de pièce capturée : " .. tostring(r.message))
end))
push(helpers.runTest("ui latrunculorum : choix du retrait par tap", function()
  local etat = construire({
    {
      2,
      3,
      2
    },
    {
      4,
      3,
      2
    },
    {
      2,
      5,
      2
    },
    {
      4,
      5,
      2
    },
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
      8,
      1,
      2
    },
    {
      8,
      8,
      2
    },
    {
      3,
      3,
      3
    },
    {
      3,
      5,
      3
    }
  }, 1)
  local retraits = Logique.retraits(etat)
  helpers.assertEqual(#retraits, 2, "deux retraits proposés")
  local cases = { }
  for _index_0 = 1, #retraits do
    local c = retraits[_index_0]
    cases[Logique.idx(c.x, c.y)] = true
  end
  helpers.assertTrue(cases[idx(3, 3)] and cases[idx(3, 5)], "les deux pièces marquées sont listées")
  local txt = Logique.etat_texte(etat)
  helpers.assertTrue((txt:find("Choisissez la pièce à retirer")) ~= nil, "choix de retrait annoncé : " .. tostring(txt))
  local r = Logique.tap(etat, 8, 1)
  helpers.assertFalse(r.joue, "un tap hors retrait ne joue pas")
  helpers.assertTrue((r.message:find("Choisissez la pièce à retirer")) ~= nil, "message de retrait exigé : " .. tostring(r.message))
  local r2 = Logique.tap(etat, 3, 3)
  helpers.assertTrue(r2.joue, "retrait joué au tap")
  helpers.assertEqual(etat.jeu.b[idx(3, 3)], 0, "pièce retirée du plateau")
  helpers.assertEqual(etat.jeu.b[idx(3, 5)], 3, "l'autre marque reste, pour le tour suivant")
  helpers.assertEqual(etat.jeu.trait, 1, "le retrait ne change PAS le trait")
  local r3 = Logique.tap(etat, 1, 1)
  helpers.assertFalse(r3.joue, "sélection de la pièce à jouer")
  local r4 = Logique.tap(etat, 1, 2)
  helpers.assertTrue(r4.joue, "coup normal joué après le retrait")
  return helpers.assertEqual(etat.jeu.trait, 2, "là le tour passe à l'adversaire")
end))
push(helpers.runTest("ui latrunculorum : message de retrait — fraîche, mûre unique, vrai choix", function()
  local etat = construire({
    {
      2,
      3,
      2
    },
    {
      4,
      3,
      2
    },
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
      8,
      1,
      2
    },
    {
      8,
      8,
      2
    },
    {
      3,
      3,
      3
    }
  }, 1)
  etat.jeu.src[idx(3, 3)] = "e"
  helpers.assertEqual(#etat.jeu:pieces_a_retirer(), 0, "marque fraîche : rien à retirer")
  local txt = Logique.etat_texte(etat)
  helpers.assertTrue((txt:find("Retirez vos pièces capturées")) == nil, "PAS de message de retrait pour une marque fraîche : " .. tostring(txt))
  etat.jeu.src[idx(3, 3)] = "m"
  helpers.assertEqual(#etat.jeu:pieces_a_retirer(), 1, "marque mûre : une pièce à retirer")
  helpers.assertEqual(#Logique.retraits(etat), 0, "mais aucun coup retrait (marque unique)")
  local txt2 = Logique.etat_texte(etat)
  helpers.assertTrue((txt2:find("Retirez vos pièces capturées")) == nil, "PAS de message pour une marque unique : " .. tostring(txt2))
  etat.jeu.b[idx(3, 5)] = 3
  etat.jeu.b[idx(2, 5)] = 2
  etat.jeu.b[idx(4, 5)] = 2
  etat.jeu.src[idx(3, 5)] = "m"
  etat.jeu:recalculer_hachage()
  helpers.assertEqual(#Logique.retraits(etat), 2, "deux coups retrait")
  local txt3 = Logique.etat_texte(etat)
  return helpers.assertTrue((txt3:find("Retirez vos pièces capturées")) ~= nil, "message présent quand un tap peut retirer : " .. tostring(txt3))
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
push(helpers.runTest("ui latrunculorum : le compteur ignore les pièces marquées", function()
  local etat = construire({
    {
      1,
      1,
      1
    },
    {
      2,
      1,
      1
    },
    {
      3,
      1,
      3
    },
    {
      4,
      1,
      3
    },
    {
      8,
      8,
      2
    },
    {
      7,
      8,
      2
    },
    {
      6,
      8,
      2
    }
  }, 1)
  local txt = Logique.etat_texte(etat)
  helpers.assertTrue((txt:find("Blancs 2, Noirs 3")) ~= nil, "seules les actives dans le décompte affiché : " .. tostring(txt))
  return helpers.assertTrue((txt:find("Blancs 4, Noirs 3")) == nil, "les marquées ne sont pas comptées : " .. tostring(txt))
end))
push(helpers.runTest("ui latrunculorum : aucun retournement du plateau", function()
  helpers.assertEqual(Ui.def.orientation, nil, "def.orientation absent")
  helpers.assertEqual(Logique.vers_jeu, nil, "Logique.vers_jeu absent")
  return helpers.assertEqual(Logique.vers_ecran, nil, "Logique.vers_ecran absent")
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
  if c.type == "retrait" then
    return "retrait:" .. tostring(c.x) .. "," .. tostring(c.y)
  end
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
  if coup.type == "retrait" then
    helpers.assertEqual(jeu.trait, trait, "un retrait machine NE change pas le trait")
  else
    helpers.assertEqual(jeu.trait, 3 - trait, "trait basculé après le coup machine")
  end
  return adv:fermer()
end))
push(helpers.runTest("ui latrunculorum : disposition 8x8 + barre de 4 boutons dans l'écran", function()
  local d = D.calculer({
    ecran_w = 800,
    ecran_h = 1100,
    colonnes = 8,
    lignes = 8,
    nb_boutons = 4,
    taille_min_icone = 40,
    marge = 8
  })
  helpers.assertTrue(d.plateau.u > 0, "taille de case positive")
  helpers.assertEqual(d.plateau.w, d.plateau.h, "plateau carré 8x8")
  helpers.assertTrue(d.plateau.x >= 0 and d.plateau.y >= 0, "plateau dans l'écran")
  helpers.assertTrue(d.plateau.x + d.plateau.w <= 800, "plateau dans la largeur")
  helpers.assertTrue(d.plateau.y + d.plateau.h <= 1100, "plateau dans la hauteur")
  helpers.assertTrue(d.barre and d.barre.icone >= 40, "icônes >= taille minimale")
  for i = 1, 4 do
    local r = D.bouton_rect(d, i)
    helpers.assertTrue(r.x >= 0 and r.x + r.w <= 800, "bouton " .. tostring(i) .. " dans l'écran (x)")
    helpers.assertTrue(r.y >= 0 and r.y + r.h <= 1100, "bouton " .. tostring(i) .. " dans l'écran (y)")
  end
  local d2 = D.calculer({
    ecran_w = 1100,
    ecran_h = 800,
    colonnes = 8,
    lignes = 8,
    nb_boutons = 4,
    taille_min_icone = 40,
    marge = 8
  })
  for i = 1, 4 do
    local r = D.bouton_rect(d2, i)
    helpers.assertTrue(r.x >= 0 and r.x + r.w <= 1100, "bouton " .. tostring(i) .. " paysage (x)")
    helpers.assertTrue(r.y >= 0 and r.y + r.h <= 800, "bouton " .. tostring(i) .. " paysage (y)")
  end
end))
push(helpers.runTest("ui latrunculorum : aucun bouton « Terminer »", function()
  local def = Ui.def
  helpers.assertEqual(def.boutons_extra, nil, "boutons_extra supprimé")
  helpers.assertEqual(def.action_extra, nil, "action_extra supprimé")
  helpers.assertEqual(def.extra_actif, nil, "extra_actif supprimé")
  helpers.assertEqual(Logique.terminer, nil, "Logique.terminer supprimé")
  helpers.assertEqual(Logique.suite, nil, "Logique.suite supprimé")
  helpers.assertEqual(Logique.coup_chemin, nil, "Logique.coup_chemin supprimé")
  return helpers.assertEqual(Logique.continuable, nil, "Logique.continuable supprimé")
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
  def.importer(tostring(j:exporter()) .. "\njournal=")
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
push(helpers.runTest("def.latrunculorum : les pièces retirables sont surlignées au dessin", function()
  local def = Ui.def
  local Blitbuffer = require("ffi/blitbuffer")
  local rects = { }
  local bb_faux = {
    fill = (function() end),
    paintRect = function(_, x, y, w, h, color)
      rects[#rects + 1] = {
        x = x,
        y = y,
        w = w,
        h = h,
        color = color
      }
    end,
    paintCircle = (function() end)
  }
  local j = Latrunculorum.nouveau()
  j.phase = 2
  j.pp = {
    20,
    20
  }
  local _list_0 = {
    {
      2,
      3,
      2
    },
    {
      4,
      3,
      2
    },
    {
      2,
      5,
      2
    },
    {
      4,
      5,
      2
    },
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
      8,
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
  j.b[idx(3, 3)] = 3
  j.b[idx(3, 5)] = 3
  j.trait = 1
  j:recalculer_hachage()
  helpers.assertTrue(def.importer(tostring(j:exporter()) .. "\njournal="), "position importée")
  rects = { }
  local u = 100
  def.dessiner(bb_faux, u, {
    nuit = false,
    orientation = false,
    u = u
  })
  local surlignees = { }
  for _index_0 = 1, #rects do
    local r = rects[_index_0]
    if r.color == Blitbuffer.COLOR_GREEN then
      surlignees[#surlignees + 1] = r
    end
  end
  local attendu = { }
  attendu[3 * 100 + 3] = true
  attendu[3 * 100 + 5] = true
  for _index_0 = 1, #surlignees do
    local r = surlignees[_index_0]
    local cx = floor((r.x + r.w / 2) / 100) + 1
    local cy = floor((r.y + r.h / 2) / 100) + 1
    helpers.assertTrue(attendu[cx * 100 + cy] == true, "surlignage sur une case retirable (" .. tostring(cx) .. "," .. tostring(cy) .. ")")
    attendu[cx * 100 + cy] = nil
  end
  return helpers.assertEqual(#surlignees, 2, "exactement les deux pièces retirables sont surlignées")
end))
push(helpers.runTest("def.latrunculorum : destinations dessinees seulement si ctx.aide", function()
  local def = Ui.def
  local Blitbuffer = require("ffi/blitbuffer")
  local rects = { }
  local bb_faux = {
    fill = (function() end),
    paintRect = function(_, x, y, w, h, color)
      rects[#rects + 1] = {
        x = x,
        y = y,
        w = w,
        h = h,
        color = color
      }
    end,
    paintCircle = (function() end)
  }
  local j = Latrunculorum.nouveau()
  j.phase = 2
  j.pp = {
    20,
    20
  }
  local _list_0 = {
    {
      2,
      3,
      2
    },
    {
      4,
      3,
      2
    },
    {
      2,
      5,
      2
    },
    {
      4,
      5,
      2
    },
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
      8,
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
  helpers.assertTrue(def.importer(tostring(j:exporter()) .. "\njournal="), "position importée")
  helpers.assertFalse(def.est_finie(), "partie en cours")
  def.tap(1, 1)
  local u = 100
  local vertes
  vertes = function(aide)
    rects = { }
    def.dessiner(bb_faux, u, {
      nuit = false,
      orientation = false,
      u = u,
      aide = aide
    })
    local n = 0
    for _index_0 = 1, #rects do
      local r = rects[_index_0]
      if r.color == Blitbuffer.COLOR_GREEN then
        n = n + 1
      end
    end
    return n
  end
  local contient
  contient = function(liste, x, y, w, h)
    for _index_0 = 1, #liste do
      local r = liste[_index_0]
      if r.color == Blitbuffer.COLOR_GREEN and r.x == x and r.y == y and r.w == w and r.h == h then
        return true
      end
    end
    return false
  end
  rects = { }
  def.dessiner(bb_faux, u, {
    nuit = false,
    orientation = false,
    u = u,
    aide = false
  })
  local sans
  do
    local _accum_0 = { }
    local _len_0 = 1
    for _index_0 = 1, #rects do
      local r = rects[_index_0]
      _accum_0[_len_0] = r
      _len_0 = _len_0 + 1
    end
    sans = _accum_0
  end
  helpers.assertTrue(contient(sans, 2, 2, u - 4, u - 4), "pion sélectionné toujours surligné sans aide")
  helpers.assertFalse(contient(sans, 25, 125, u / 2, u / 2), "pas de destination (1,2) sans aide")
  rects = { }
  def.dessiner(bb_faux, u, {
    nuit = false,
    orientation = false,
    u = u,
    aide = true
  })
  local avec
  do
    local _accum_0 = { }
    local _len_0 = 1
    for _index_0 = 1, #rects do
      local r = rects[_index_0]
      _accum_0[_len_0] = r
      _len_0 = _len_0 + 1
    end
    avec = _accum_0
  end
  helpers.assertTrue(contient(avec, 2, 2, u - 4, u - 4), "sélection toujours surlignée avec aide")
  helpers.assertTrue(contient(avec, 25, 125, u / 2, u / 2), "destination (1,2) présente avec aide")
  return helpers.assertTrue(vertes(true) > vertes(false), "l'aide ajoute des destinations")
end))
local SAV_UTILISATEUR = [==[LATRUN 1
trait 1
phase 2
pp 20 20
demi 0
nul_apres 60
raison -
b 1 1 1 1 1 1 1 1 1 2 3 0 2 2 0 1 1 0 0 2 2 2 0 1 0 0 0 0 0 2 0 1 1 2 0 0 0 2 2 1 2 2 0 0 0 0 0 1 2 0 2 2 0 2 0 1 0 0 0 2 0 2 1 1
src ----------j-----------------------------------------------------
pile 42
s 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 1 1 0 0 0 0 0 ---------------------------------------------------------------- -
s 0 0 0 0 0 0 0 1 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 2 1 1 0 0 -366819356 799094364 ---------------------------------------------------------------- -
s 0 0 0 0 0 0 0 1 0 0 0 0 0 2 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 1 1 1 1 0 797638282 2035135282 ---------------------------------------------------------------- -
s 0 0 0 0 0 0 0 1 0 0 0 0 0 2 0 1 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 2 1 2 1 0 172423998 448414494 ---------------------------------------------------------------- -
s 0 0 0 0 0 0 0 1 0 0 0 0 0 2 0 1 0 0 2 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 1 1 2 2 0 -1171525974 279758226 ---------------------------------------------------------------- -
s 0 0 0 0 0 0 0 1 0 0 0 0 0 2 0 1 0 0 2 0 0 0 0 0 0 0 0 0 0 0 0 1 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 2 1 3 2 0 -57828418 -1224065634 ---------------------------------------------------------------- -
s 0 0 0 0 0 0 0 1 0 0 0 0 0 2 0 1 0 0 2 0 0 0 0 0 0 0 0 0 0 0 0 1 0 0 0 0 0 0 2 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 1 1 3 3 0 -2092755486 -1221035414 ---------------------------------------------------------------- -
s 0 0 0 0 0 0 0 1 0 0 0 0 0 2 0 1 0 0 2 0 0 0 0 1 0 0 0 0 0 0 0 1 0 0 0 0 0 0 2 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 2 1 4 3 0 2096659110 -1604060074 ---------------------------------------------------------------- -
s 0 0 0 0 0 0 0 1 0 0 0 0 0 2 0 1 0 0 2 0 0 0 0 1 0 0 0 0 0 0 0 1 0 0 0 0 0 0 2 0 0 0 0 0 0 0 0 0 0 0 2 0 0 0 0 0 0 0 0 0 0 0 0 0 1 1 4 4 0 320495346 -135783910 ---------------------------------------------------------------- -
s 0 0 0 0 0 0 1 1 0 0 0 0 0 2 0 1 0 0 2 0 0 0 0 1 0 0 0 0 0 0 0 1 0 0 0 0 0 0 2 0 0 0 0 0 0 0 0 0 0 0 2 0 0 0 0 0 0 0 0 0 0 0 0 0 2 1 5 4 0 1683374356 -1388545956 ---------------------------------------------------------------- -
s 0 0 0 0 0 0 1 1 0 0 0 0 0 2 0 1 0 0 2 0 0 0 0 1 0 0 0 0 0 2 0 1 0 0 0 0 0 0 2 0 0 0 0 0 0 0 0 0 0 0 2 0 0 0 0 0 0 0 0 0 0 0 0 0 1 1 5 5 0 -163495718 -1580727790 ---------------------------------------------------------------- -
s 0 0 0 0 0 1 1 1 0 0 0 0 0 2 0 1 0 0 2 0 0 0 0 1 0 0 0 0 0 2 0 1 0 0 0 0 0 0 2 0 0 0 0 0 0 0 0 0 0 0 2 0 0 0 0 0 0 0 0 0 0 0 0 0 2 1 6 5 0 -1768130518 -2138902366 ---------------------------------------------------------------- -
s 0 0 0 0 0 1 1 1 0 0 0 0 0 2 0 1 0 0 2 0 0 0 0 1 0 0 0 2 0 2 0 1 0 0 0 0 0 0 2 0 0 0 0 0 0 0 0 0 0 0 2 0 0 0 0 0 0 0 0 0 0 0 0 0 1 1 6 6 0 -438387312 223411360 ---------------------------------------------------------------- -
s 0 0 0 0 1 1 1 1 0 0 0 0 0 2 0 1 0 0 2 0 0 0 0 1 0 0 0 2 0 2 0 1 0 0 0 0 0 0 2 0 0 0 0 0 0 0 0 0 0 0 2 0 0 0 0 0 0 0 0 0 0 0 0 0 2 1 7 6 0 2101509826 -1944993510 ---------------------------------------------------------------- -
s 0 0 0 0 1 1 1 1 0 0 0 0 0 2 0 1 0 0 2 0 2 0 0 1 0 0 0 2 0 2 0 1 0 0 0 0 0 0 2 0 0 0 0 0 0 0 0 0 0 0 2 0 0 0 0 0 0 0 0 0 0 0 0 0 1 1 7 7 0 547539338 -243170062 ---------------------------------------------------------------- -
s 0 0 0 1 1 1 1 1 0 0 0 0 0 2 0 1 0 0 2 0 2 0 0 1 0 0 0 2 0 2 0 1 0 0 0 0 0 0 2 0 0 0 0 0 0 0 0 0 0 0 2 0 0 0 0 0 0 0 0 0 0 0 0 0 2 1 8 7 0 -868240842 -499363546 ---------------------------------------------------------------- -
s 0 0 0 1 1 1 1 1 0 0 0 0 0 2 0 1 0 0 2 0 2 2 0 1 0 0 0 2 0 2 0 1 0 0 0 0 0 0 2 0 0 0 0 0 0 0 0 0 0 0 2 0 0 0 0 0 0 0 0 0 0 0 0 0 1 1 8 8 0 1480414600 1433631960 ---------------------------------------------------------------- -
s 0 0 1 1 1 1 1 1 0 0 0 0 0 2 0 1 0 0 2 0 2 2 0 1 0 0 0 2 0 2 0 1 0 0 0 0 0 0 2 0 0 0 0 0 0 0 0 0 0 0 2 0 0 0 0 0 0 0 0 0 0 0 0 0 2 1 9 8 0 1933021174 -934546074 ---------------------------------------------------------------- -
s 0 0 1 1 1 1 1 1 0 0 0 0 0 2 0 1 0 0 2 0 2 2 0 1 0 0 0 2 0 2 0 1 0 0 0 0 0 0 2 0 0 0 0 0 0 0 0 0 0 0 2 0 0 2 0 0 0 0 0 0 0 0 0 0 1 1 9 9 0 1939179400 1274584 ---------------------------------------------------------------- -
s 0 1 1 1 1 1 1 1 0 0 0 0 0 2 0 1 0 0 2 0 2 2 0 1 0 0 0 2 0 2 0 1 0 0 0 0 0 0 2 0 0 0 0 0 0 0 0 0 0 0 2 0 0 2 0 0 0 0 0 0 0 0 0 0 2 1 10 9 0 982672256 1436782960 ---------------------------------------------------------------- -
s 0 1 1 1 1 1 1 1 0 0 0 0 0 2 0 1 0 0 2 0 2 2 0 1 0 0 0 2 0 2 0 1 0 0 0 0 0 0 2 0 0 0 0 0 0 0 0 0 0 0 2 0 0 2 0 0 0 0 0 0 0 2 0 0 1 1 10 10 0 1592860942 -1999946370 ---------------------------------------------------------------- -
s 0 1 1 1 1 1 1 1 0 0 0 0 0 2 0 1 0 0 2 0 2 2 0 1 0 0 0 2 0 2 0 1 0 0 0 0 0 0 2 0 0 0 0 0 0 0 0 1 0 0 2 0 0 2 0 0 0 0 0 0 0 2 0 0 2 1 11 10 0 -1352280710 97127058 ---------------------------------------------------------------- -
s 0 1 1 1 1 1 1 1 0 0 0 0 0 2 0 1 0 0 2 0 2 2 0 1 0 0 0 2 0 2 0 1 0 0 0 0 0 0 2 0 0 2 0 0 0 0 0 1 0 0 2 0 0 2 0 0 0 0 0 0 0 2 0 0 1 1 11 11 0 -1707199236 554673652 ---------------------------------------------------------------- -
s 0 1 1 1 1 1 1 1 0 0 0 0 0 2 0 1 0 0 2 0 2 2 0 1 0 0 0 2 0 2 0 1 0 0 0 0 0 0 2 1 0 2 0 0 0 0 0 1 0 0 2 0 0 2 0 0 0 0 0 0 0 2 0 0 2 1 12 11 0 -49409448 -6650904 ---------------------------------------------------------------- -
s 0 1 1 1 1 1 1 1 0 0 0 0 0 2 0 1 0 0 2 0 2 2 0 1 0 0 0 2 0 2 0 1 0 2 0 0 0 0 2 1 0 2 0 0 0 0 0 1 0 0 2 0 0 2 0 0 0 0 0 0 0 2 0 0 1 1 12 12 0 1111527214 1303700222 ---------------------------------------------------------------- -
s 0 1 1 1 1 1 1 1 0 0 0 0 0 2 0 1 0 0 2 0 2 2 0 1 0 0 0 2 0 2 0 1 0 2 0 0 0 0 2 1 0 2 0 0 0 0 0 1 0 0 2 0 0 2 0 1 0 0 0 0 0 2 0 0 2 1 13 12 0 -745479894 -1802176766 ---------------------------------------------------------------- -
s 0 1 1 1 1 1 1 1 0 0 0 0 0 2 0 1 0 0 2 0 2 2 0 1 0 0 0 2 0 2 0 1 0 2 0 0 0 0 2 1 0 2 0 0 0 0 0 1 2 0 2 0 0 2 0 1 0 0 0 0 0 2 0 0 1 1 13 13 0 -2074614518 -215946590 ---------------------------------------------------------------- -
s 0 1 1 1 1 1 1 1 0 0 0 0 0 2 0 1 0 0 2 0 2 2 0 1 0 0 0 2 0 2 0 1 0 2 0 0 0 0 2 1 0 2 0 0 0 0 0 1 2 0 2 0 0 2 0 1 0 0 0 0 0 2 0 1 2 1 14 13 0 -236034338 2071082350 ---------------------------------------------------------------- -
s 0 1 1 1 1 1 1 1 0 0 0 0 0 2 0 1 0 0 2 0 2 2 0 1 0 0 0 2 0 2 0 1 0 2 0 0 0 0 2 1 0 2 0 0 0 0 0 1 2 0 2 2 0 2 0 1 0 0 0 0 0 2 0 1 1 1 14 14 0 1354916340 1948871964 ---------------------------------------------------------------- -
s 1 1 1 1 1 1 1 1 0 0 0 0 0 2 0 1 0 0 2 0 2 2 0 1 0 0 0 2 0 2 0 1 0 2 0 0 0 0 2 1 0 2 0 0 0 0 0 1 2 0 2 2 0 2 0 1 0 0 0 0 0 2 0 1 2 1 15 14 0 -658962210 -9040018 ---------------------------------------------------------------- -
s 1 1 1 1 1 1 1 1 0 0 0 0 0 2 0 1 0 0 2 0 2 2 0 1 0 0 0 2 0 2 0 1 0 2 0 0 0 2 2 1 0 2 0 0 0 0 0 1 2 0 2 2 0 2 0 1 0 0 0 0 0 2 0 1 1 1 15 15 0 -1327619904 -2080934480 ---------------------------------------------------------------- -
s 1 1 1 1 1 1 1 1 1 0 0 0 0 2 0 1 0 0 2 0 2 2 0 1 0 0 0 2 0 2 0 1 0 2 0 0 0 2 2 1 0 2 0 0 0 0 0 1 2 0 2 2 0 2 0 1 0 0 0 0 0 2 0 1 2 1 16 15 0 -289559366 -1973207438 ---------------------------------------------------------------- -
s 1 1 1 1 1 1 1 1 1 0 0 0 0 2 0 1 0 0 2 0 2 2 0 1 0 0 0 2 0 2 0 1 0 2 0 0 0 2 2 1 0 2 0 0 0 0 0 1 2 0 2 2 0 2 0 1 0 0 0 2 0 2 0 1 1 1 16 16 0 1411954368 241147824 ---------------------------------------------------------------- -
s 1 1 1 1 1 1 1 1 1 0 0 0 0 2 0 1 1 0 2 0 2 2 0 1 0 0 0 2 0 2 0 1 0 2 0 0 0 2 2 1 0 2 0 0 0 0 0 1 2 0 2 2 0 2 0 1 0 0 0 2 0 2 0 1 2 1 17 16 0 962092362 1137123042 ---------------------------------------------------------------- -
s 1 1 1 1 1 1 1 1 1 0 0 0 0 2 0 1 1 0 2 0 2 2 0 1 0 2 0 2 0 2 0 1 0 2 0 0 0 2 2 1 0 2 0 0 0 0 0 1 2 0 2 2 0 2 0 1 0 0 0 2 0 2 0 1 1 1 17 17 0 1745619052 1059090532 ---------------------------------------------------------------- -
s 1 1 1 1 1 1 1 1 1 0 0 0 0 2 0 1 1 0 2 0 2 2 0 1 1 2 0 2 0 2 0 1 0 2 0 0 0 2 2 1 0 2 0 0 0 0 0 1 2 0 2 2 0 2 0 1 0 0 0 2 0 2 0 1 2 1 18 17 0 201760438 248066758 ---------------------------------------------------------------- -
s 1 1 1 1 1 1 1 1 1 0 0 0 0 2 0 1 1 0 2 2 2 2 0 1 1 2 0 2 0 2 0 1 0 2 0 0 0 2 2 1 0 2 0 0 0 0 0 1 2 0 2 2 0 2 0 1 0 0 0 2 0 2 0 1 1 1 18 18 0 -2094748452 200259700 ---------------------------------------------------------------- -
s 1 1 1 1 1 1 1 1 1 0 0 0 0 2 0 1 1 0 2 2 2 2 0 1 1 2 0 2 0 2 0 1 1 2 0 0 0 2 2 1 0 2 0 0 0 0 0 1 2 0 2 2 0 2 0 1 0 0 0 2 0 2 0 1 2 1 19 18 0 -717500106 -1224161210 ---------------------------------------------------------------- -
s 1 1 1 1 1 1 1 1 1 0 0 0 0 2 0 1 1 0 2 2 2 2 0 1 1 2 0 2 0 2 0 1 1 2 0 0 0 2 2 1 2 2 0 0 0 0 0 1 2 0 2 2 0 2 0 1 0 0 0 2 0 2 0 1 1 1 19 19 0 1013521574 2146307734 ---------------------------------------------------------------- -
s 1 1 1 1 1 1 1 1 1 0 0 0 0 2 0 1 1 0 2 2 2 2 0 1 1 2 0 2 0 2 0 1 1 2 0 0 0 2 2 1 2 2 0 0 0 0 0 1 2 0 2 2 0 2 0 1 0 0 0 2 0 2 1 1 2 1 20 19 0 -1743173136 386859488 ---------------------------------------------------------------- -
s 1 1 1 1 1 1 1 1 1 0 0 0 2 2 0 1 1 0 2 2 2 2 0 1 1 2 0 2 0 2 0 1 1 2 0 0 0 2 2 1 2 2 0 0 0 0 0 1 2 0 2 2 0 2 0 1 0 0 0 2 0 2 1 1 1 2 20 20 0 -1155105976 836772088 ---------------------------------------------------------------- -
]==]
push(helpers.runTest("ui latrunculorum : vraie sauvegarde de l'utilisateur rejouée au tap", function()
  local def = Ui.def
  def.nouvelle_partie_humaine()
  helpers.assertTrue(def.importer(SAV_UTILISATEUR .. "\njournal="), "sauvegarde réelle importée")
  helpers.assertFalse(def.est_finie(), "partie non finie")
  local avant = def.coups_joues()
  local r1 = def.tap(8, 4)
  helpers.assertFalse(r1, "taper (8,4) sélectionne sans jouer")
  helpers.assertEqual(def.coups_joues(), avant, "la sélection ne joue rien")
  local r2 = def.tap(7, 4)
  helpers.assertTrue(r2, "(8,4)->(7,4) joué au tap")
  return helpers.assertEqual(def.coups_joues(), avant + 1, "le coup est bien dans l'historique du moteur")
end))
push(helpers.runTest("ui latrunculorum : tap sur la case libérée par le retrait automatique", function()
  local etat = construire({
    {
      5,
      4,
      1
    },
    {
      7,
      5,
      1
    },
    {
      6,
      5,
      2
    },
    {
      6,
      6,
      2
    },
    {
      8,
      8,
      2
    },
    {
      1,
      1,
      2
    },
    {
      1,
      8,
      1
    },
    {
      8,
      1,
      1
    }
  }, 1)
  local j = etat.jeu
  local r = Logique.tap(etat, 5, 4)
  helpers.assertFalse(r.joue, "sélection du blanc")
  r = Logique.tap(etat, 5, 5)
  helpers.assertTrue(r.joue, "e4->e5 joué au tap")
  helpers.assertEqual(j.b[idx(6, 5)], 4, "noir f5 marqué")
  Logique.tap(etat, 8, 8)
  r = Logique.tap(etat, 8, 7)
  helpers.assertTrue(r.joue, "1er coup du Noir")
  helpers.assertEqual(j.b[idx(6, 5)], 4, "le noir marqué est toujours là")
  Logique.tap(etat, 1, 8)
  r = Logique.tap(etat, 1, 7)
  helpers.assertTrue(r.joue, "coup du Blanc")
  helpers.assertEqual(j.trait, 2, "trait aux Noirs")
  helpers.assertEqual(j.b[idx(6, 5)], 0, "case (6,5) vidée dès le retour du trait")
  helpers.assertTrue((Logique.etat_texte(etat):find("Retirez")) == nil, "aucun message « Retirez » : aucun retrait n'est jouable")
  r = Logique.tap(etat, 6, 6)
  helpers.assertFalse(r.joue, "sélection du noir voisin")
  r = Logique.tap(etat, 6, 5)
  helpers.assertTrue(r.joue, "le Noir joue sur la case libérée")
  return helpers.assertEqual(j.b[idx(6, 5)], 2, "pièce noire sur la case libérée")
end))
push(helpers.runTest("ui latrunculorum : « Retirez » seulement si un tap peut retirer", function()
  local etat = construire({
    {
      2,
      3,
      2
    },
    {
      4,
      3,
      2
    },
    {
      3,
      3,
      3
    },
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
  etat.jeu.src[idx(3, 3)] = "m"
  etat.jeu:recalculer_hachage()
  helpers.assertEqual(#etat.jeu:pieces_a_retirer(), 1, "une marque mûre")
  helpers.assertEqual(#Logique.retraits(etat), 0, "aucun coup retrait (marque unique)")
  local txt = Logique.etat_texte(etat)
  helpers.assertTrue((txt:find("Retirez")) == nil, "pas de message « Retirez » : " .. tostring(txt))
  local etat2 = construire({
    {
      2,
      3,
      2
    },
    {
      4,
      3,
      2
    },
    {
      2,
      5,
      2
    },
    {
      4,
      5,
      2
    },
    {
      3,
      3,
      3
    },
    {
      3,
      5,
      3
    },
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
  etat2.jeu.src[idx(3, 3)] = "m"
  etat2.jeu.src[idx(3, 5)] = "m"
  etat2.jeu:recalculer_hachage()
  helpers.assertEqual(#Logique.retraits(etat2), 2, "deux coups retrait")
  local txt2 = Logique.etat_texte(etat2)
  return helpers.assertTrue((txt2:find("Retirez")) ~= nil, "message « Retirez » avec un vrai choix : " .. tostring(txt2))
end))
if not helpers.report(results) then
  os.exit(1)
end
return print("All tests passed")
