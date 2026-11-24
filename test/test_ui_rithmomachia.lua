local helpers = require("test.helpers")
local V = require("victoires_ui")
local Moteur = require("ai_rithmomachia")
local floor
floor = math.floor
local Reglages = (require("bg_ouverture")).Reglages
local store = { }
Reglages.data_dir = "./tests/tmp"
Reglages.new_settings = function(chemin)
  local _update_0 = chemin
  store[_update_0] = store[_update_0] or { }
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
local globaux = { }
_G.G_reader_settings = {
  readSetting = function(_, cle)
    return globaux[cle]
  end,
  saveSetting = function(_, cle, v)
    globaux[cle] = v
  end,
  close = function()
    return true
  end
}
local results = { }
local push
push = function(v)
  results[#results + 1] = v
end
local B, N = Moteur.BLANC, Moteur.NOIR
push(helpers.runTest("interface pure : destinations du moteur, capture après le mouvement", function()
  local ai = Moteur.vide()
  ai:placer("rond", B, 5, 4, 4)
  ai:placer("rond", N, 5, 4, 6)
  ai.trait = B
  helpers.assertTrue(V.piece_du_trait(ai, 4, 4), "la pièce blanche est bien au trait")
  local dests = ai:destinations({
    4,
    4
  })
  helpers.assertEqual(#dests, 4, "quatre diagonales (contrat du moteur)")
  for _index_0 = 1, #dests do
    local d = dests[_index_0]
    helpers.assertTrue(d.regulier, "un rond ne se déplace que régulièrement")
  end
  local opts = ai:captures_apres({
    4,
    4
  }, {
    5,
    5
  }, { }, nil)
  helpers.assertEqual(#opts, 1, "une victime possible après le mouvement")
  local coup = {
    type = "mouvement",
    depart = {
      4,
      4
    },
    arrivee = {
      5,
      5
    },
    victimes = { },
    victimes_avant = { },
    relais = nil,
    choix = { }
  }
  helpers.assertTrue(ai:coup_legal(coup), "coup sans victime légal")
  ai:jouer(coup)
  helpers.assertTrue(ai:piece(4, 6), "aucune capture automatique")
  helpers.assertEqual(#ai.reserve[B], 0, "la réserve reste vide")
  local ai2 = Moteur.vide()
  ai2:placer("rond", B, 5, 4, 4)
  ai2:placer("rond", N, 5, 4, 6)
  ai2.trait = B
  local avec = {
    type = "mouvement",
    depart = {
      4,
      4
    },
    arrivee = {
      5,
      5
    },
    victimes = {
      opts[1]
    },
    victimes_avant = { },
    relais = nil,
    choix = { }
  }
  helpers.assertTrue(ai2:coup_legal(avec), "coup avec la victime légal")
  ai2:jouer(avec)
  helpers.assertFalse(ai2:piece(4, 6), "la victime retenue a été retirée")
  return helpers.assertEqual(#ai2.reserve[B], 1, "la victime entre en réserve")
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
push(helpers.runTest("interface pure : pyramide victime -> une lecture par option (bloc / étage)", function()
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
  local opts = ai:captures_apres({
    3,
    3
  }, {
    4,
    4
  }, { }, nil)
  helpers.assertEqual(#opts, 2, "bloc et étage")
  local bloc, etage = nil, nil
  for _index_0 = 1, #opts do
    local v = opts[_index_0]
    if v.etage then
      etage = v
    else
      bloc = v
    end
  end
  helpers.assertTrue(bloc and etage, "une option « en bloc » et une option « étage »")
  helpers.assertEqual(bloc.pos[1], etage.pos[1], "même case de victime")
  helpers.assertEqual(bloc.pos[2], etage.pos[2], "même case de victime")
  helpers.assertNotEqual(bloc.etage, etage.etage, "lectures distinctes")
  local _list_0 = {
    bloc,
    etage
  }
  for _index_0 = 1, #_list_0 do
    local v = _list_0[_index_0]
    local copie = Moteur.importer(ai:exporter())
    local coup = {
      type = "mouvement",
      depart = {
        3,
        3
      },
      arrivee = {
        4,
        4
      },
      victimes = {
        v
      },
      victimes_avant = { },
      relais = nil,
      choix = { }
    }
    helpers.assertTrue(copie:coup_legal(coup), "chaque lecture est un coup légal")
    copie:jouer(coup)
    helpers.assertEqual(#copie.reserve[B], 1, "la victime (bloc ou étage) entre en réserve")
  end
end))
push(helpers.runTest("interface pure : état sérialisé après coup", function()
  local ai = Moteur.vide()
  ai:placer("rond", B, 5, 4, 4)
  ai:placer("rond", N, 5, 4, 12)
  ai:placer("rond", N, 3, 8, 14)
  ai.trait = B
  local coup = {
    type = "mouvement",
    depart = {
      4,
      4
    },
    arrivee = {
      3,
      3
    },
    victimes = { },
    victimes_avant = { },
    relais = nil,
    choix = { }
  }
  helpers.assertTrue(ai:coup_legal(coup), "coup simple légal")
  ai:jouer(coup)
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
push(helpers.runTest("interface : tailles d'icones par défaut, minima de texte déclarés", function()
  local mod = require("board_games_rithmomachia")
  local def = mod.def
  helpers.assertEqual(def.taille_min_icone, nil, "aucune surcharge du minimum d'icône")
  helpers.assertEqual(def.taille_max_icone, nil, "aucune surcharge du maximum d'icône")
  helpers.assertEqual(def.texte_lignes, 8, "8 lignes de texte garanties")
  return helpers.assertEqual(def.texte_min_car, 40, "40 caractères de large garantis")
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
local plateau_bascule
plateau_bascule = function(compteur)
  return {
    rafraichir_barre = function()
      compteur.n = compteur.n + 1
    end
  }
end
local trouver_bascule
trouver_bascule = function(d, p)
  local _list_0 = d.boutons_extra(p)
  for _index_0 = 1, #_list_0 do
    local b = _list_0[_index_0]
    if b.nom == "Sans vérification" then
      return b
    end
  end
  return nil
end
local derniere_ligne
derniere_ligne = function(lignes)
  return lignes[#lignes]
end
push(helpers.runTest("bascule sans vérification : activées par défaut", function()
  local mod = require("board_games_rithmomachia")
  local d = mod.def
  d.nouvelle_partie_humaine()
  helpers.assertFalse(mod.S.jeu.sans_verification, "moteur : vérifications actives")
  helpers.assertEqual(derniere_ligne(d.texte_statut()), "Vérifications activées", "ligne d'état")
  local b = trouver_bascule(d, { })
  helpers.assertTrue(b ~= nil, "bouton présent dans les extras")
  return helpers.assertEqual(b.icone, "check", "icône des vérifications actives")
end))
push(helpers.runTest("bascule sans vérification : bascule l'état et la ligne d'état", function()
  local mod = require("board_games_rithmomachia")
  local d = mod.def
  local compteur = {
    n = 0
  }
  local b = trouver_bascule(d, plateau_bascule(compteur))
  b.rappel()
  helpers.assertTrue(mod.S.jeu.sans_verification, "S.jeu.sans_verification = vrai (moteur)")
  helpers.assertEqual(derniere_ligne(d.texte_statut()), "Vérifications désactivées", "ligne d'état")
  helpers.assertEqual(compteur.n, 1, "barre rafraîchie une fois")
  helpers.assertEqual(globaux.rithmomachia_sans_verification, true, "état mémorisé")
  trouver_bascule(d, plateau_bascule(compteur)).rappel()
  return helpers.assertFalse(mod.S.jeu.sans_verification, "retour aux vérifications actives")
end))
push(helpers.runTest("bascule sans vérification : l'icône du bouton suit l'état", function()
  local mod = require("board_games_rithmomachia")
  local d = mod.def
  local p = plateau_bascule({
    n = 0
  })
  local actif = trouver_bascule(d, p)
  helpers.assertEqual(actif.icone, "check", "vérifications actives")
  actif.rappel()
  local desactive = trouver_bascule(d, p)
  helpers.assertEqual(desactive.icone, "dogear.abandoned", "vérifications désactivées")
  helpers.assertNotEqual(actif.icone, desactive.icone, "icône inversée")
  helpers.assertTrue(desactive.actif, "bouton actionnable (non grisé)")
  helpers.assertTrue(d.extra_actif("Sans vérification"), "extra_actif vrai (bascule)")
  desactive.rappel()
  return helpers.assertFalse(mod.S.jeu.sans_verification, "retour aux vérifications actives")
end))
push(helpers.runTest("bascule sans vérification : nouvelle partie réactive", function()
  local mod = require("board_games_rithmomachia")
  local d = mod.def
  local p = plateau_bascule({
    n = 0
  })
  trouver_bascule(d, p).rappel()
  helpers.assertTrue(mod.S.jeu.sans_verification, "désactivées avant la nouvelle partie")
  d.nouvelle_partie_humaine()
  helpers.assertFalse(mod.S.jeu.sans_verification, "nouvelle partie : vérifications actives")
  helpers.assertEqual(derniere_ligne(d.texte_statut()), "Vérifications activées", "ligne d'état")
  return helpers.assertFalse(globaux.rithmomachia_sans_verification, "état mémorisé remis à zéro")
end))
push(helpers.runTest("bascule sans vérification : relue au rechargement", function()
  local mod = require("board_games_rithmomachia")
  local d = mod.def
  local p = plateau_bascule({
    n = 0
  })
  d.nouvelle_partie_humaine()
  trouver_bascule(d, p).rappel()
  mod.S.jeu.sans_verification = false
  d.charger_sauvegarde()
  helpers.assertTrue(mod.S.jeu.sans_verification, "le réglage mémorisé est relu")
  helpers.assertEqual(derniere_ligne(d.texte_statut()), "Vérifications désactivées", "ligne d'état")
  return d.nouvelle_partie_humaine()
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
local faux = require("test.faux_koreader")
local Rith = require("board_games_rithmomachia")
local RithS = Rith.S
local affiche
affiche = function()
  return faux.UIManager.affichages[#faux.UIManager.affichages]
end
local reinit_affichages
reinit_affichages = function()
  faux.UIManager.affichages = { }
  faux.UIManager.fermetures = { }
end
local preparer
preparer = function(ai)
  RithS.jeu = ai
  RithS.coups_joues = 0
  RithS.journal = { }
  RithS.selection, RithS.dests, RithS.capture_apres = nil, nil, nil
  RithS.capture_avant = nil
  RithS.reserve_selection, RithS.message = nil, ""
  return ai
end
local position_capture
position_capture = function()
  local ai = Moteur.vide()
  ai:placer("rond", B, 5, 4, 4)
  ai:placer("rond", N, 5, 4, 6)
  ai.trait = B
  return preparer(ai)
end
local position_deux_victimes
position_deux_victimes = function()
  local ai = Moteur.vide()
  ai:placer("rond", B, 5, 4, 4)
  ai:placer("rond", N, 5, 4, 6)
  ai:placer("rond", N, 5, 6, 6)
  ai.trait = B
  return preparer(ai)
end
local position_pyramide
position_pyramide = function()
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
  return preparer(ai)
end
local position_avant
position_avant = function()
  local ai = Moteur.vide()
  ai:placer("rond", B, 5, 4, 4)
  ai:placer("rond", N, 5, 5, 5)
  ai:placer("rond", N, 5, 7, 7)
  ai.trait = B
  return preparer(ai)
end
local position_avant_seule
position_avant_seule = function()
  local ai = Moteur.vide()
  ai:placer("rond", B, 5, 4, 4)
  ai:placer("rond", N, 5, 5, 5)
  ai.trait = B
  return preparer(ai)
end
local position_deux_avant
position_deux_avant = function()
  local ai = Moteur.vide()
  ai:placer("rond", B, 5, 4, 4)
  ai:placer("rond", N, 5, 2, 2)
  ai:placer("rond", N, 5, 2, 4)
  ai.trait = B
  return preparer(ai)
end
push(helpers.runTest("interaction : mouvement sans capture possible joué directement", function()
  local ai = Moteur.vide()
  ai:placer("rond", B, 5, 4, 4)
  ai.trait = B
  preparer(ai)
  reinit_affichages()
  Rith.def.tap(4, 4)
  helpers.assertTrue(RithS.dests, "destinations du moteur")
  Rith.def.tap(5, 5)
  helpers.assertEqual(RithS.capture_apres, nil, "aucune phase de capture")
  helpers.assertEqual(#faux.UIManager.affichages, 0, "aucun dialogue")
  helpers.assertEqual(Rith.def.coups_joues(), 1, "le coup est joué directement")
  return helpers.assertEqual(RithS.journal[1], "e4d5", "journal du coup")
end))
push(helpers.runTest("interaction : capture possible -> phase de capture, sélection puis désélection", function()
  local ai = position_capture()
  reinit_affichages()
  Rith.def.tap(4, 4)
  Rith.def.tap(5, 5)
  helpers.assertTrue(RithS.capture_apres, "phase de capture après le mouvement")
  helpers.assertEqual(#RithS.capture_apres.options, 1, "une victime possible")
  helpers.assertEqual(RithS.capture_apres.arrivee[1], 5, "la pièce est montrée sur l'arrivée")
  helpers.assertEqual(RithS.capture_apres.arrivee[2], 5, "la pièce est montrée sur l'arrivée")
  helpers.assertEqual(#faux.UIManager.affichages, 0, "aucune liste de choix de coups")
  helpers.assertEqual(Rith.def.coups_joues(), 0, "rien n'est joué sans validation")
  helpers.assertTrue(ai:piece(4, 6), "aucune capture automatique")
  Rith.def.tap(4, 6)
  helpers.assertTrue(RithS.capture_apres.choisies["4,6"] ~= nil, "victime retenue")
  Rith.def.tap(4, 6)
  helpers.assertEqual(RithS.capture_apres.choisies["4,6"], nil, "victime retirée au second tap")
  return helpers.assertEqual(Rith.def.coups_joues(), 0, "toujours rien de joué")
end))
push(helpers.runTest("interaction : validation -> coup joué avec exactement les victimes choisies", function()
  local ai = position_capture()
  Rith.def.tap(4, 4)
  Rith.def.tap(5, 5)
  Rith.def.tap(4, 6)
  helpers.assertEqual(Rith.def.tap(5, 5), true, "validation en touchant sa propre pièce")
  helpers.assertEqual(Rith.def.coups_joues(), 1, "coup joué")
  helpers.assertEqual(RithS.journal[1], "e4d5xe6", "journal avec la victime choisie")
  helpers.assertFalse(ai:piece(4, 6), "la victime choisie est retirée")
  helpers.assertEqual(#ai.reserve[B], 1, "victime en réserve")
  return helpers.assertEqual(RithS.capture_apres, nil, "phase terminée")
end))
push(helpers.runTest("interaction : victimes multiples -> seules les cochées sont prises", function()
  local ai = position_deux_victimes()
  Rith.def.tap(4, 4)
  Rith.def.tap(5, 5)
  helpers.assertEqual(#RithS.capture_apres.options, 2, "deux victimes possibles")
  Rith.def.tap(4, 6)
  helpers.assertEqual(Rith.def.tap(5, 5), true, "validation en touchant sa propre pièce")
  helpers.assertEqual(Rith.def.coups_joues(), 1, "coup joué")
  helpers.assertEqual(RithS.journal[1], "e4d5xe6", "journal : une seule victime")
  helpers.assertFalse(ai:piece(4, 6), "la victime cochée est retirée")
  helpers.assertTrue(ai:piece(6, 6), "l'autre victime reste sur le plateau")
  return helpers.assertEqual(#ai.reserve[B], 1, "une seule victime en réserve")
end))
push(helpers.runTest("interaction : validation sans victime -> coup sans capture", function()
  local ai = position_capture()
  Rith.def.tap(4, 4)
  Rith.def.tap(5, 5)
  helpers.assertEqual(Rith.def.tap(5, 5), true, "validation sans victime")
  helpers.assertEqual(Rith.def.coups_joues(), 1, "coup joué")
  helpers.assertEqual(RithS.journal[1], "e4d5", "journal sans victime")
  helpers.assertTrue(ai:piece(4, 6), "la victime épargnée reste sur le plateau")
  return helpers.assertEqual(#ai.reserve[B], 0, "réserve intacte")
end))
push(helpers.runTest("interaction : victime pyramidale -> dialogue modal (bloc / étage / Annuler)", function()
  local ai = position_pyramide()
  Rith.def.tap(3, 3)
  Rith.def.tap(4, 4)
  helpers.assertTrue(RithS.capture_apres, "phase de capture après le mouvement")
  helpers.assertEqual(#RithS.capture_apres.options, 2, "bloc et étage")
  reinit_affichages()
  Rith.def.tap(5, 5)
  local d = affiche()
  helpers.assertTrue(d and d.modal, "dialogue de capture modal")
  helpers.assertEqual(d.title, "Choix de capture", "titre du dialogue")
  helpers.assertEqual(#d.buttons, 3, "bloc + étage + Annuler")
  helpers.assertEqual(Rith.def.coups_joues(), 0, "rien n'est joué avant le choix");
  (d.buttons[3][1]).callback()
  helpers.assertEqual(RithS.capture_apres.choisies["5,5"], nil, "annulation : rien de retenu")
  reinit_affichages()
  Rith.def.tap(5, 5)
  local d2 = affiche();
  (d2.buttons[2][1]).callback()
  local choisie = RithS.capture_apres.choisies["5,5"]
  helpers.assertTrue(choisie and choisie.etage, "étage retenu")
  helpers.assertEqual(Rith.def.coups_joues(), 0, "la coche ne joue rien")
  helpers.assertEqual(Rith.def.tap(4, 4), true, "validation")
  helpers.assertEqual(Rith.def.coups_joues(), 1, "coup joué")
  helpers.assertEqual(RithS.journal[1], "f3e4xd5:1", "journal avec l'étage capturé")
  return helpers.assertEqual(#ai.reserve[B], 1, "l'étage entre en réserve")
end))
push(helpers.runTest("interaction : capture avant -> cocher puis décocher une victime", function()
  position_avant()
  reinit_affichages()
  Rith.def.tap(4, 4)
  helpers.assertTrue(RithS.capture_avant, "phase de capture avant")
  helpers.assertEqual(#RithS.capture_avant.options, 1, "une victime avant menacée")
  helpers.assertTrue(RithS.dests, "les destinations restent proposées en même temps")
  helpers.assertEqual(Rith.def.tap(5, 5), false, "cocher une victime ne joue rien")
  helpers.assertTrue(RithS.capture_avant.choisies["5,5"] ~= nil, "victime avant cochée")
  helpers.assertEqual(Rith.def.coups_joues(), 0, "aucun coup joué")
  helpers.assertEqual(#faux.UIManager.affichages, 0, "aucun dialogue (une seule lecture)")
  helpers.assertEqual(Rith.def.tap(5, 5), false, "décocher ne joue rien")
  helpers.assertEqual(RithS.capture_avant.choisies["5,5"], nil, "victime avant décochée")
  return helpers.assertEqual(RithS.capture_avant.relais, nil, "aucun relais sans victime cochée")
end))
push(helpers.runTest("interaction : capture avant -> relais unique automatique, destinations du relais", function()
  local ai = position_avant()
  Rith.def.tap(4, 4)
  Rith.def.tap(5, 5)
  helpers.assertEqual(Rith.def.tap(4, 4), false, "valider la phase ne joue rien")
  local ca = RithS.capture_avant
  helpers.assertEqual(tostring(ca.relais[1]) .. "," .. tostring(ca.relais[2]), "5,5", "relais unique automatique")
  helpers.assertEqual(RithS.selection[1], 5, "la pièce est montrée sur le relais")
  helpers.assertEqual(RithS.selection[2], 5, "la pièce est montrée sur le relais")
  local attendues = ai:destinations({
    4,
    4
  }, {
    5,
    5
  }, {
    ca.choisies["5,5"]
  })
  local vues = { }
  local _list_0 = RithS.dests
  for _index_0 = 1, #_list_0 do
    local d = _list_0[_index_0]
    vues[tostring(d.x) .. "," .. tostring(d.y)] = true
    helpers.assertTrue(d.regulier, "régulier uniquement depuis le relais (" .. tostring(d.x) .. "," .. tostring(d.y) .. ")")
  end
  helpers.assertEqual(#RithS.dests, #attendues - 1, "destinations du relais, case de départ exclue")
  helpers.assertTrue(vues["6,6"], "le relais ouvre (6,6)")
  helpers.assertFalse(vues["4,4"], "la case de départ est exclue")
  helpers.assertFalse(vues["3,3"], "(3,3) n'est pas un régulier depuis le relais")
  return helpers.assertEqual(Rith.def.coups_joues(), 0, "toujours rien de joué")
end))
push(helpers.runTest("interaction : capture avant -> plusieurs victimes, relais choisi par le joueur", function()
  local ai = position_deux_avant()
  Rith.def.tap(4, 4)
  helpers.assertEqual(#RithS.capture_avant.options, 2, "deux victimes avant")
  Rith.def.tap(2, 2)
  Rith.def.tap(2, 4)
  local ca = RithS.capture_avant
  helpers.assertEqual(#Rith.UI.victimes_retenues(ca.choisies), 2, "deux victimes cochées")
  helpers.assertEqual(Rith.def.tap(4, 4), false, "validation : attente du relais")
  helpers.assertTrue(ca.attente_relais, "le relais reste à choisir")
  helpers.assertEqual(ca.relais, nil, "aucun relais automatique")
  helpers.assertEqual(RithS.dests, nil, "aucune destination pendant l'attente")
  helpers.assertEqual(Rith.def.coups_joues(), 0, "rien n'est joué")
  Rith.def.tap(2, 4)
  helpers.assertEqual(tostring(ca.relais[1]) .. "," .. tostring(ca.relais[2]), "2,4", "relais choisi")
  helpers.assertFalse(ca.attente_relais, "plus d'attente du relais")
  local vues = { }
  local _list_0 = RithS.dests
  for _index_0 = 1, #_list_0 do
    local d = _list_0[_index_0]
    vues[tostring(d.x) .. "," .. tostring(d.y)] = true
    helpers.assertTrue(d.regulier, "régulier uniquement depuis le relais")
  end
  helpers.assertTrue(vues["1,5"], "le relais (2,4) ouvre (1,5)")
  helpers.assertFalse(vues["3,1"], "(3,1) vient de l'AUTRE victime, pas de ce relais")
  helpers.assertEqual(Rith.def.tap(3, 5), true, "coup joué (aucune capture après)")
  helpers.assertEqual(RithS.journal[1], "e4xg2,g4>g4f5", "journal : victimes avant + relais")
  helpers.assertEqual(Rith.def.coups_joues(), 1, "un seul coup")
  helpers.assertFalse(ai:piece(2, 2), "première victime avant retirée")
  helpers.assertFalse(ai:piece(2, 4), "seconde victime avant (relais) retirée")
  helpers.assertFalse(ai:piece(4, 4), "la case de départ est vide")
  helpers.assertEqual(ai:piece(3, 5).valeur, 5, "la pièce est arrivée en (3,5)")
  return helpers.assertEqual(#ai.reserve[B], 2, "les deux victimes rejoignent la réserve")
end))
push(helpers.runTest("interaction : capture avant seule -> coup joué directement", function()
  local ai = position_avant_seule()
  Rith.def.tap(4, 4)
  Rith.def.tap(5, 5)
  Rith.def.tap(4, 4)
  helpers.assertEqual(RithS.capture_apres, nil, "aucune capture possible après")
  helpers.assertEqual(Rith.def.tap(6, 6), true, "coup joué directement")
  helpers.assertEqual(RithS.journal[1], "e4xd5>d5c6", "journal : victime avant + relais")
  helpers.assertEqual(RithS.capture_avant, nil, "phase terminée")
  helpers.assertFalse(ai:piece(5, 5), "la victime avant est retirée")
  helpers.assertFalse(ai:piece(4, 4), "la case de départ est vide")
  helpers.assertEqual(ai:piece(6, 6).valeur, 5, "la pièce est arrivée en (6,6)")
  return helpers.assertEqual(#ai.reserve[B], 1, "une victime en réserve")
end))
push(helpers.runTest("interaction : capture avant + capture après -> un seul coup complet", function()
  local ai = position_avant()
  Rith.def.tap(4, 4)
  Rith.def.tap(5, 5)
  Rith.def.tap(4, 4)
  helpers.assertEqual(Rith.def.tap(6, 6), false, "une capture après reste possible : rien n'est joué")
  local ca = RithS.capture_apres
  helpers.assertTrue(ca, "phase de capture après le mouvement")
  helpers.assertEqual(#ca.options, 1, "une victime après")
  helpers.assertEqual(tostring(ca.victimes_avant[1].pos[1]) .. "," .. tostring(ca.victimes_avant[1].pos[2]), "5,5", "les victimes avant sont reportées dans la phase après")
  helpers.assertEqual(tostring(ca.relais[1]) .. "," .. tostring(ca.relais[2]), "5,5", "le relais est reporté")
  helpers.assertEqual(Rith.def.coups_joues(), 0, "aucune capture automatique")
  Rith.def.tap(7, 7)
  helpers.assertEqual(Rith.def.tap(6, 6), true, "validation sur la pièce (montrée sur l'arrivée)")
  helpers.assertEqual(RithS.journal[1], "e4xd5>d5c6xb7", "journal : avant + relais + après")
  helpers.assertEqual(Rith.def.coups_joues(), 1, "un seul coup pour les deux captures")
  helpers.assertFalse(ai:piece(5, 5), "victime AVANT retirée")
  helpers.assertFalse(ai:piece(7, 7), "victime APRÈS retirée")
  helpers.assertFalse(ai:piece(4, 4), "la case de départ est vide")
  helpers.assertEqual(ai:piece(6, 6).valeur, 5, "la pièce est arrivée en (6,6)")
  return helpers.assertEqual(#ai.reserve[B], 2, "les deux victimes en réserve")
end))
push(helpers.runTest("interaction : capture avant -> la capture après reste facultative", function()
  local ai = position_avant()
  Rith.def.tap(4, 4)
  Rith.def.tap(5, 5)
  Rith.def.tap(4, 4)
  Rith.def.tap(6, 6)
  helpers.assertTrue(RithS.capture_apres, "phase de capture après")
  helpers.assertEqual(Rith.def.tap(6, 6), true, "validation sans victime après")
  helpers.assertEqual(RithS.journal[1], "e4xd5>d5c6", "journal : victime avant seule")
  helpers.assertFalse(ai:piece(5, 5), "la victime avant est retirée")
  helpers.assertTrue(ai:piece(7, 7), "la victime après est épargnée")
  return helpers.assertEqual(#ai.reserve[B], 1, "une seule victime en réserve")
end))
push(helpers.runTest("interaction : capture avant -> abandon (case non pertinente, désélection)", function()
  local ai = position_avant()
  Rith.def.tap(4, 4)
  Rith.def.tap(5, 5)
  Rith.def.tap(4, 4)
  helpers.assertTrue(RithS.capture_avant.relais, "phase validée")
  helpers.assertEqual(Rith.def.tap(8, 16), false, "case non pertinente : rien n'est joué")
  helpers.assertEqual(RithS.capture_avant, nil, "phase abandonnée")
  helpers.assertEqual(RithS.selection, nil, "plus de sélection")
  helpers.assertEqual(RithS.dests, nil, "plus de destination")
  helpers.assertEqual(Rith.def.coups_joues(), 0, "aucun coup joué")
  helpers.assertEqual(#RithS.journal, 0, "journal intact")
  helpers.assertTrue(ai:piece(5, 5), "la victime est toujours sur le plateau")
  helpers.assertTrue(ai:piece(4, 4), "la pièce n'a pas bougé")
  helpers.assertEqual(#ai.reserve[B], 0, "réserve intacte")
  Rith.def.tap(4, 4)
  helpers.assertTrue(RithS.capture_avant, "phase de capture avant")
  helpers.assertEqual(Rith.def.tap(4, 4), false, "désélection : rien n'est joué")
  helpers.assertEqual(RithS.capture_avant, nil, "phase abandonnée")
  return helpers.assertTrue(ai:piece(4, 4), "la pièce n'a pas bougé")
end))
push(helpers.runTest("interaction : capture avant non cochée -> destination jouée comme avant", function()
  position_avant()
  Rith.def.tap(4, 4)
  helpers.assertTrue(RithS.capture_avant, "victimes avant mises en évidence")
  helpers.assertEqual(Rith.def.tap(3, 3), false, "une capture après reste possible")
  local ca = RithS.capture_apres
  helpers.assertTrue(ca, "phase de capture après le mouvement")
  helpers.assertEqual(ca.depart[1], 4, "le mouvement part de la case d'origine")
  helpers.assertEqual(ca.depart[2], 4, "le mouvement part de la case d'origine")
  helpers.assertEqual(#ca.victimes_avant, 0, "aucune victime avant")
  helpers.assertEqual(ca.relais, nil, "aucun relais")
  helpers.assertEqual(RithS.capture_avant, nil, "la phase avant est close")
  return helpers.assertEqual(#ca.options, 1, "la victime avant reste capturable après le mouvement")
end))
local U = 20
local RAYON_AVANT = floor(U / 3)
local RAYON_CAPTURE = floor(U / 4)
local cercles = { }
local BB = package.loaded["ffi/blitbuffer"]
BB.COLOR_GRAY_A = 0xAAAAAA
BB.COLOR_GRAY_E = 0xEEEEEE
BB.COLOR_GRAY_8 = 0x888888
BB.new = function(largeur, hauteur)
  local bb = { }
  bb.L = largeur or 0
  bb.H = hauteur or 0
  bb.fill = (function() end)
  bb.getWidth = function(self)
    return self.L
  end
  bb.getHeight = function(self)
    return self.H
  end
  bb.getType = function(self)
    return 1
  end
  bb.paintCircle = function(self, x, y, r, c, p)
    cercles[#cercles + 1] = {
      x = x,
      y = y,
      r = r
    }
  end
  bb.paintRect = (function() end)
  bb.blitFrom = (function() end)
  bb.setRotation = (function() end)
  bb.free = (function() end)
  bb.rotatedCopy = function(self, deg)
    local rc = { }
    rc.L = self.L
    rc.H = self.H
    rc.getWidth = function(self)
      return self.L
    end
    rc.getHeight = function(self)
      return self.H
    end
    rc.free = (function() end)
    rc.blitFrom = (function() end)
    return rc
  end
  return bb
end
local dessiner_cercles
dessiner_cercles = function()
  cercles = { }
  Rith.def.dessiner((BB.new(8 * U, 16 * U)), U, {
    nuit = false,
    orientation = false,
    u = U,
    aide = true
  })
  return cercles
end
push(helpers.runTest("interaction : capture avant -> victimes cernees, marque distincte des destinations", function()
  position_avant()
  Rith.def.tap(4, 4)
  local marques
  do
    local _accum_0 = { }
    local _len_0 = 1
    local _list_0 = dessiner_cercles()
    for _index_0 = 1, #_list_0 do
      local c = _list_0[_index_0]
      if c.r == RAYON_AVANT then
        _accum_0[_len_0] = c
        _len_0 = _len_0 + 1
      end
    end
    marques = _accum_0
  end
  helpers.assertEqual(#marques, 1, "une victime avant cerclée")
  helpers.assertEqual(marques[1].x, floor(4.5 * U), "case (5,5) : colonne")
  helpers.assertEqual(marques[1].y, floor(4.5 * U), "case (5,5) : rangée")
  helpers.assertNotEqual(RAYON_AVANT, RAYON_CAPTURE, "rayons distincts")
  local captures
  do
    local _accum_0 = { }
    local _len_0 = 1
    for _index_0 = 1, #cercles do
      local c = cercles[_index_0]
      if c.r == RAYON_CAPTURE then
        _accum_0[_len_0] = c
        _len_0 = _len_0 + 1
      end
    end
    captures = _accum_0
  end
  helpers.assertTrue(#captures > 0, "les destinations capturantes restent marquées")
  Rith.def.tap(5, 5)
  return helpers.assertEqual(#((function()
    local _accum_0 = { }
    local _len_0 = 1
    local _list_0 = dessiner_cercles()
    for _index_0 = 1, #_list_0 do
      local c = _list_0[_index_0]
      if c.r == RAYON_AVANT then
        _accum_0[_len_0] = c
        _len_0 = _len_0 + 1
      end
    end
    return _accum_0
  end)()), 0, "victime cochée : plus de cercle")
end))
local NOIR_BB = BB.COLOR_BLACK
local BLANC_BB = BB.COLOR_WHITE
local GRIS_BB = BB.COLOR_GRAY_E
local RAYON_U40 = floor(40 * 0.4)
local avec_tampons
avec_tampons = function(fn)
  local ancien_new = BB.new
  local ancien_texte = package.loaded["ui/rendertext"].renderUtf8Text
  local tampons = { }
  BB.new = function(largeur, hauteur)
    local rec = {
      largeur = largeur,
      hauteur = hauteur,
      fond = nil,
      rects = { },
      cercles = { },
      texte = nil
    }
    tampons[#tampons + 1] = rec
    local buf = {
      rec = rec,
      fill = function(_, c)
        rec.fond = c
      end,
      getWidth = function()
        return largeur
      end,
      getHeight = function()
        return hauteur
      end,
      paintCircle = function(_, x, y, r, c)
        rec.cercles[#rec.cercles + 1] = {
          r = r,
          couleur = c
        }
      end,
      paintRect = function(_, x, y, w, h, c)
        rec.rects[#rec.rects + 1] = {
          w = w,
          h = h,
          couleur = c
        }
      end,
      blitFrom = (function() end),
      setRotation = (function() end),
      free = (function() end)
    }
    return buf
  end
  package.loaded["ui/rendertext"].renderUtf8Text = function(_, bb, x, y, face, texte, gras, alt, couleur)
    if bb and bb.rec then
      bb.rec.texte = {
        texte = texte,
        couleur = couleur
      }
    end
  end
  local ok, res = pcall(fn, tampons, ancien_new)
  BB.new = ancien_new
  package.loaded["ui/rendertext"].renderUtf8Text = ancien_texte
  if not (ok) then
    error(res)
  end
  return tampons
end
local piece
piece = function(couleur, forme, valeur)
  return {
    couleur = couleur,
    forme = forme,
    valeur = valeur
  }
end
push(helpers.runTest("sprites : pièce NOIRE -> forme noire, chiffre blanc", function()
  local t = avec_tampons(function()
    return Rith.UI.construire_sprite((piece(N, "rond", 25)), 40, { }, false)
  end)
  helpers.assertEqual(#t, 1, "un tampon")
  local r = t[1]
  helpers.assertEqual(r.fond, BLANC_BB, "fond = couleur de la case claire (aucun carré noir)")
  helpers.assertNotEqual(r.fond, NOIR_BB, "le fond n'est plus la couleur de la pièce")
  local clairs
  do
    local _accum_0 = { }
    local _len_0 = 1
    local _list_0 = r.cercles
    for _index_0 = 1, #_list_0 do
      local c = _list_0[_index_0]
      if c.couleur == BLANC_BB then
        _accum_0[_len_0] = c
        _len_0 = _len_0 + 1
      end
    end
    clairs = _accum_0
  end
  helpers.assertEqual(#clairs, 0, "aucun trait blanc (ni forme ni contour)")
  local noirs
  do
    local _accum_0 = { }
    local _len_0 = 1
    local _list_0 = r.cercles
    for _index_0 = 1, #_list_0 do
      local c = _list_0[_index_0]
      if c.couleur == NOIR_BB then
        _accum_0[_len_0] = c
        _len_0 = _len_0 + 1
      end
    end
    noirs = _accum_0
  end
  helpers.assertTrue(#noirs > 0, "la forme est peinte en NOIR")
  helpers.assertEqual(noirs[1].r, RAYON_U40, "forme pleine au rayon nominal")
  helpers.assertTrue(r.texte ~= nil, "chiffre dessiné")
  helpers.assertEqual(r.texte.couleur, BLANC_BB, "chiffre BLANC sur la forme noire")
  return helpers.assertEqual(r.texte.texte, "25", "valeur de la pièce")
end))
push(helpers.runTest("sprites : pièce BLANCHE -> forme blanche, contour noir 2 px, chiffre noir", function()
  local t = avec_tampons(function()
    return Rith.UI.construire_sprite((piece(B, "rond", 25)), 40, { }, true)
  end)
  helpers.assertEqual(#t, 1, "un tampon")
  local r = t[1]
  helpers.assertEqual(r.fond, GRIS_BB, "fond = couleur de la case grise (aucun carré blanc)")
  helpers.assertNotEqual(r.fond, BLANC_BB, "le fond n'est plus la couleur de la pièce")
  local formes
  do
    local _accum_0 = { }
    local _len_0 = 1
    local _list_0 = r.cercles
    for _index_0 = 1, #_list_0 do
      local c = _list_0[_index_0]
      if c.couleur == BLANC_BB then
        _accum_0[_len_0] = c
        _len_0 = _len_0 + 1
      end
    end
    formes = _accum_0
  end
  local contour
  do
    local _accum_0 = { }
    local _len_0 = 1
    local _list_0 = r.cercles
    for _index_0 = 1, #_list_0 do
      local c = _list_0[_index_0]
      if c.couleur == NOIR_BB then
        _accum_0[_len_0] = c
        _len_0 = _len_0 + 1
      end
    end
    contour = _accum_0
  end
  helpers.assertTrue(#formes > 0, "la forme est peinte en BLANC")
  helpers.assertEqual(formes[1].r, RAYON_U40, "forme pleine au rayon nominal")
  helpers.assertTrue(#contour > 0, "contour NOIR présent")
  helpers.assertEqual(contour[1].r, RAYON_U40 + 2, "contour de 2 px d'épaisseur")
  helpers.assertTrue(r.texte ~= nil, "chiffre dessiné")
  return helpers.assertEqual(r.texte.couleur, NOIR_BB, "chiffre NOIR sur la forme blanche")
end))
push(helpers.runTest("sprites : pyramide -> même règle que les autres formes", function()
  local pyramide
  pyramide = function(couleur)
    return {
      couleur = couleur,
      forme = "pyramide",
      etages = {
        {
          forme = "rond",
          valeur = 16
        },
        {
          forme = "carre",
          valeur = 25
        }
      }
    }
  end
  local t = avec_tampons(function()
    Rith.UI.construire_sprite((pyramide(N)), 40, { }, false)
    return Rith.UI.construire_sprite((pyramide(B)), 40, { }, true)
  end)
  local noire, blanche = t[1], t[2]
  helpers.assertEqual(#((function()
    local _accum_0 = { }
    local _len_0 = 1
    local _list_0 = noire.rects
    for _index_0 = 1, #_list_0 do
      local x = _list_0[_index_0]
      if x.couleur == BLANC_BB then
        _accum_0[_len_0] = x
        _len_0 = _len_0 + 1
      end
    end
    return _accum_0
  end)()), 0, "pyramide noire : aucune bande claire")
  helpers.assertTrue(#((function()
    local _accum_0 = { }
    local _len_0 = 1
    local _list_0 = noire.rects
    for _index_0 = 1, #_list_0 do
      local x = _list_0[_index_0]
      if x.couleur == NOIR_BB then
        _accum_0[_len_0] = x
        _len_0 = _len_0 + 1
      end
    end
    return _accum_0
  end)()) > 0, "pyramide noire : bandes noires")
  helpers.assertTrue(#((function()
    local _accum_0 = { }
    local _len_0 = 1
    local _list_0 = blanche.rects
    for _index_0 = 1, #_list_0 do
      local x = _list_0[_index_0]
      if x.couleur == BLANC_BB then
        _accum_0[_len_0] = x
        _len_0 = _len_0 + 1
      end
    end
    return _accum_0
  end)()) > 0, "pyramide blanche : forme blanche")
  helpers.assertTrue(#((function()
    local _accum_0 = { }
    local _len_0 = 1
    local _list_0 = blanche.rects
    for _index_0 = 1, #_list_0 do
      local x = _list_0[_index_0]
      if x.couleur == NOIR_BB then
        _accum_0[_len_0] = x
        _len_0 = _len_0 + 1
      end
    end
    return _accum_0
  end)()) > 0, "pyramide blanche : contour noir")
  helpers.assertEqual(noire.texte.couleur, BLANC_BB, "chiffre blanc sur pyramide noire")
  return helpers.assertEqual(blanche.texte.couleur, NOIR_BB, "chiffre noir sur pyramide blanche")
end))
push(helpers.runTest("sprites : cache par couleur de case (fond jamais contrastant)", function()
  local ai = Moteur.vide()
  ai:placer("rond", N, 25, 1, 1)
  ai:placer("rond", B, 25, 2, 1)
  ai.trait = B
  preparer(ai)
  RithS.sprites = { }
  RithS.sprite_u = nil
  local U_SPRITE = 20
  local t = avec_tampons(function(tampons, creer_dest)
    return Rith.def.dessiner((creer_dest(8 * U_SPRITE, 16 * U_SPRITE)), U_SPRITE, {
      nuit = false,
      orientation = false,
      u = U_SPRITE
    })
  end)
  helpers.assertEqual(#t, 2, "un tampon par couleur de case")
  local fonds
  do
    local _accum_0 = { }
    local _len_0 = 1
    for _index_0 = 1, #t do
      local r = t[_index_0]
      _accum_0[_len_0] = r.fond
      _len_0 = _len_0 + 1
    end
    fonds = _accum_0
  end
  helpers.assertEqual(#((function()
    local _accum_0 = { }
    local _len_0 = 1
    for _index_0 = 1, #fonds do
      local f = fonds[_index_0]
      if f == NOIR_BB then
        _accum_0[_len_0] = f
        _len_0 = _len_0 + 1
      end
    end
    return _accum_0
  end)()), 0, "aucun fond noir")
  local par_fond = { }
  for _index_0 = 1, #t do
    local r = t[_index_0]
    par_fond[r.fond] = r
  end
  local noire, blanche = par_fond[GRIS_BB], par_fond[BLANC_BB]
  helpers.assertTrue(noire ~= nil, "la pièce noire a un fond de case grise")
  helpers.assertTrue(blanche ~= nil, "la pièce blanche a un fond de case claire")
  helpers.assertEqual(#((function()
    local _accum_0 = { }
    local _len_0 = 1
    local _list_0 = noire.cercles
    for _index_0 = 1, #_list_0 do
      local c = _list_0[_index_0]
      if c.couleur == BLANC_BB then
        _accum_0[_len_0] = c
        _len_0 = _len_0 + 1
      end
    end
    return _accum_0
  end)()), 0, "pièce noire : aucun trait clair")
  helpers.assertTrue(#((function()
    local _accum_0 = { }
    local _len_0 = 1
    local _list_0 = noire.cercles
    for _index_0 = 1, #_list_0 do
      local c = _list_0[_index_0]
      if c.couleur == NOIR_BB then
        _accum_0[_len_0] = c
        _len_0 = _len_0 + 1
      end
    end
    return _accum_0
  end)()) > 0, "pièce noire : forme noire")
  helpers.assertTrue(#((function()
    local _accum_0 = { }
    local _len_0 = 1
    local _list_0 = blanche.cercles
    for _index_0 = 1, #_list_0 do
      local c = _list_0[_index_0]
      if c.couleur == BLANC_BB then
        _accum_0[_len_0] = c
        _len_0 = _len_0 + 1
      end
    end
    return _accum_0
  end)()) > 0, "pièce blanche : forme blanche")
  return helpers.assertTrue(#((function()
    local _accum_0 = { }
    local _len_0 = 1
    local _list_0 = blanche.cercles
    for _index_0 = 1, #_list_0 do
      local c = _list_0[_index_0]
      if c.couleur == NOIR_BB then
        _accum_0[_len_0] = c
        _len_0 = _len_0 + 1
      end
    end
    return _accum_0
  end)()) > 0, "pièce blanche : contour noir")
end))
local ETAGES_BLANCS = {
  {
    forme = "rond",
    valeur = 1
  },
  {
    forme = "rond",
    valeur = 4
  },
  {
    forme = "triangle",
    valeur = 9
  },
  {
    forme = "triangle",
    valeur = 16
  },
  {
    forme = "carre",
    valeur = 25
  },
  {
    forme = "carre",
    valeur = 36
  }
}
local ETAGES_NOIRS = {
  {
    forme = "rond",
    valeur = 16
  },
  {
    forme = "triangle",
    valeur = 25
  },
  {
    forme = "triangle",
    valeur = 36
  },
  {
    forme = "carre",
    valeur = 49
  },
  {
    forme = "carre",
    valeur = 64
  }
}
local presents
presents = function(ligne)
  local _accum_0 = { }
  local _len_0 = 1
  local _list_0 = ligne.etages
  for _index_0 = 1, #_list_0 do
    local e = _list_0[_index_0]
    if e.present then
      _accum_0[_len_0] = e
      _len_0 = _len_0 + 1
    end
  end
  return _accum_0
end
local etage_de
etage_de = function(ligne, forme, valeur)
  local _list_0 = ligne.etages
  for _index_0 = 1, #_list_0 do
    local e = _list_0[_index_0]
    if e.forme == forme and e.valeur == valeur then
      return e
    end
  end
  return nil
end
push(helpers.runTest("aperçu : position initiale -> 6 étages blancs (91), 5 noirs (190)", function()
  local lignes = Rith.UI.etages_pyramides(Moteur.nouveau({ }))
  helpers.assertEqual(#lignes, 2, "deux rangées (Blancs puis Noirs)")
  local blanche, noire = lignes[1], lignes[2]
  helpers.assertEqual(blanche.couleur, B, "première rangée : les Blancs")
  helpers.assertEqual(noire.couleur, N, "seconde rangée : les Noirs")
  helpers.assertEqual(blanche.etiquette, "Blancs", "étiquette de la rangée blanche")
  helpers.assertEqual(noire.etiquette, "Noirs", "étiquette de la rangée noire")
  helpers.assertEqual(#blanche.etages, 6, "six étages blancs")
  helpers.assertEqual(#noire.etages, 5, "cinq étages noirs")
  helpers.assertEqual(#presents(blanche), 6, "tous les étages blancs sont présents")
  helpers.assertEqual(#presents(noire), 5, "tous les étages noirs sont présents")
  helpers.assertEqual(blanche.total, 91, "total blanc de la position initiale")
  helpers.assertEqual(noire.total, 190, "total noir de la position initiale")
  for i, a in ipairs(ETAGES_BLANCS) do
    local e = blanche.etages[i]
    helpers.assertEqual(e.forme, a.forme, "forme de l'étage blanc n°" .. tostring(i))
    helpers.assertEqual(e.valeur, a.valeur, "valeur de l'étage blanc n°" .. tostring(i))
  end
  for i, a in ipairs(ETAGES_NOIRS) do
    local e = noire.etages[i]
    helpers.assertEqual(e.forme, a.forme, "forme de l'étage noir n°" .. tostring(i))
    helpers.assertEqual(e.valeur, a.valeur, "valeur de l'étage noir n°" .. tostring(i))
  end
end))
push(helpers.runTest("aperçu : étage blanc manquant -> present = false, total 55", function()
  local sans_carre = {
    {
      forme = "rond",
      valeur = 1
    },
    {
      forme = "rond",
      valeur = 4
    },
    {
      forme = "triangle",
      valeur = 9
    },
    {
      forme = "triangle",
      valeur = 16
    },
    {
      forme = "carre",
      valeur = 25
    }
  }
  local ai = Moteur.vide()
  ai:placer_pyramide(B, 1, 4, sans_carre)
  ai:placer_pyramide(N, 1, 12, ETAGES_NOIRS)
  local lignes = Rith.UI.etages_pyramides(ai)
  local blanche, noire = lignes[1], lignes[2]
  local perdu = etage_de(blanche, "carre", 36)
  helpers.assertTrue(perdu ~= nil, "l'étage d'origine reste listé même absent")
  helpers.assertFalse(perdu.present, "carré 36 blanc : étage capturé -> absent")
  helpers.assertEqual(blanche.total, 55, "total blanc : 91 - 36")
  helpers.assertEqual(#presents(blanche), 5, "les cinq autres étages blancs restent présents")
  for _index_0 = 1, #sans_carre do
    local a = sans_carre[_index_0]
    local e = etage_de(blanche, a.forme, a.valeur)
    helpers.assertTrue(e ~= nil and e.present, "étage blanc " .. tostring(a.forme) .. " " .. tostring(a.valeur) .. " présent")
  end
  local noir25 = etage_de(noire, "triangle", 25)
  helpers.assertTrue(noir25 ~= nil and noir25.present, "triangle 25 noir présent")
  return helpers.assertEqual(noire.total, 190, "total noir intact")
end))
push(helpers.runTest("aperçu : pyramide noire absente du plateau -> 5 étages absents, total 0", function()
  local ai = Moteur.vide()
  ai:placer_pyramide(B, 1, 4, ETAGES_BLANCS)
  local lignes = Rith.UI.etages_pyramides(ai)
  local blanche, noire = lignes[1], lignes[2]
  helpers.assertEqual(#noire.etages, 5, "les cinq étages d'origine restent listés")
  helpers.assertEqual(#presents(noire), 0, "aucun étage noir présent")
  helpers.assertEqual(noire.total, 0, "total noir nul (pyramide absente)")
  return helpers.assertEqual(blanche.total, 91, "la rangée blanche n'est pas affectée")
end))
push(helpers.runTest("aperçu : géométrie déduite de la largeur (344 px, 0 px)", function()
  local g = Rith.UI.geometrie_apercu(344, 120)
  helpers.assertTrue(g.piece > 0, "taille de pièce strictement positive")
  helpers.assertTrue(g.piece <= 48, "taille de pièce bornée par le maximum (48 px)")
  helpers.assertTrue(g.hauteur > 0, "hauteur de bande strictement positive")
  helpers.assertEqual(g.largeur, 344, "largeur conservée")
  helpers.assertTrue(g.x_total + g.total <= g.largeur, "x_total + total tient dans la largeur")
  helpers.assertTrue(g.x_etages + 6 * g.piece <= g.largeur, "les six étages tiennent dans la largeur")
  helpers.assertEqual(Rith.UI.geometrie_apercu(2000).piece, 48, "plafond de 48 px sur large bande")
  local nulle = Rith.UI.geometrie_apercu(0, 120)
  helpers.assertEqual(nulle.hauteur, 0, "largeur nulle : hauteur nulle")
  return helpers.assertEqual(nulle.piece, 0, "largeur nulle : aucune pièce")
end))
push(helpers.runTest("aperçu : def.apercu.dessiner sur un tampon 344×120 sans erreur", function()
  preparer(Moteur.nouveau({ }))
  local bb = BB.new(344, 120)
  local ok, res = pcall(Rith.def.apercu.dessiner, bb, {
    x = 0,
    y = 0,
    w = 344,
    h = 120
  })
  helpers.assertTrue(ok, "dessiner ne lève pas d'erreur : " .. tostring(res))
  helpers.assertEqual(res, true, "dessiner peint réellement la bande (pas de sortie muette)")
  local hauteur = Rith.def.apercu.hauteur(344)
  helpers.assertTrue(hauteur > 0, "hauteur annoncée strictement positive")
  return helpers.assertTrue(hauteur <= 120, "hauteur annoncée contenue dans la bande de test")
end))
local SAV = "./tests/tmp/rithmomachia_partie.sav"
local total_etages
total_etages = function(etages)
  local s = 0
  for _index_0 = 1, #etages do
    local e = etages[_index_0]
    s = s + e.valeur
  end
  return s
end
local ecrire_sav
ecrire_sav = function(txt)
  local f = io.open(SAV, "w")
  if not (f) then
    error("écriture impossible : " .. tostring(SAV))
  end
  f:write(txt)
  return f:close()
end
local ancienne_sav
ancienne_sav = function(jeu)
  return tostring(jeu:exporter()) .. "\ncoups=0\ncfg=0,1,5,100\nfinie=0"
end
local lire_sav
lire_sav = function()
  local f = io.open(SAV, "r")
  if not (f) then
    return nil
  end
  local txt = f:read("*a")
  f:close()
  return txt
end
push(helpers.runTest("origine : partie neuve -> camp B = 91, camp N = 190", function()
  Rith.def.nouvelle_partie_humaine()
  local o = Rith.UI.pyramides_origine()
  helpers.assertEqual(#o[B], 6, "six étages d'origine pour B")
  helpers.assertEqual(#o[N], 5, "cinq étages d'origine pour N")
  helpers.assertEqual(total_etages(o[B]), 91, "origine du camp B : 91")
  return helpers.assertEqual(total_etages(o[N]), 190, "origine du camp N : 190")
end))
push(helpers.runTest("origine : ancienne sauvegarde inverse -> aperçu B = 190, N = 91", function()
  local jeu = Moteur.vide()
  jeu:placer_pyramide(B, 7, 2, ETAGES_NOIRS)
  jeu:placer_pyramide(N, 1, 15, ETAGES_BLANCS)
  jeu:recalculer_hachage()
  ecrire_sav(ancienne_sav(jeu))
  helpers.assertTrue(Rith.def.charger_sauvegarde(), "ancienne sauvegarde rechargée")
  local o = Rith.UI.pyramides_origine()
  helpers.assertEqual(total_etages(o[B]), 190, "origine déduite du camp B : 190")
  helpers.assertEqual(total_etages(o[N]), 91, "origine déduite du camp N : 91")
  local lignes = Rith.UI.etages_pyramides(Rith.S.jeu)
  helpers.assertEqual(total_etages(lignes[1].etages), 190, "étages d'origine de l'aperçu blanc")
  helpers.assertEqual(lignes[1].total, 190, "total de l'aperçu blanc")
  helpers.assertEqual(total_etages(lignes[2].etages), 91, "étages d'origine de l'aperçu noir")
  return helpers.assertEqual(lignes[2].total, 91, "total de l'aperçu noir")
end))
push(helpers.runTest("origine : ancienne sauvegarde amputée -> déduction par les étages restants", function()
  local restants
  do
    local _accum_0 = { }
    local _len_0 = 1
    for _index_0 = 1, #ETAGES_NOIRS do
      local e = ETAGES_NOIRS[_index_0]
      if not (e.forme == "carre" and e.valeur == 64) then
        _accum_0[_len_0] = e
        _len_0 = _len_0 + 1
      end
    end
    restants = _accum_0
  end
  local jeu = Moteur.vide()
  jeu:placer_pyramide(B, 7, 2, restants)
  jeu:placer_pyramide(N, 1, 15, ETAGES_BLANCS)
  jeu:recalculer_hachage()
  ecrire_sav(ancienne_sav(jeu))
  helpers.assertTrue(Rith.def.charger_sauvegarde(), "sauvegarde amputée rechargée")
  local o = Rith.UI.pyramides_origine()
  helpers.assertEqual(total_etages(o[B]), 190, "l'origine reste la liste COMPLÈTE des 190")
  helpers.assertEqual(total_etages(o[N]), 91, "l'origine de l'autre camp reste 91")
  local lignes = Rith.UI.etages_pyramides(Rith.S.jeu)
  helpers.assertEqual(lignes[1].total, 126, "total restant de la pyramide amputée")
  local perdu = nil
  local _list_0 = lignes[1].etages
  for _index_0 = 1, #_list_0 do
    local e = _list_0[_index_0]
    if e.forme == "carre" and e.valeur == 64 then
      perdu = e
    end
  end
  helpers.assertTrue(perdu ~= nil, "l'étage perdu reste listé dans l'aperçu")
  return helpers.assertFalse(perdu.present, "le carré 64 est marqué capturé")
end))
push(helpers.runTest("origine : aller-retour .sav conserve l'origine", function()
  local jeu = Moteur.vide()
  jeu:placer_pyramide(B, 7, 2, ETAGES_NOIRS)
  jeu:placer_pyramide(N, 1, 15, ETAGES_BLANCS)
  jeu:recalculer_hachage()
  ecrire_sav(ancienne_sav(jeu))
  Rith.def.charger_sauvegarde()
  helpers.assertEqual(total_etages(Rith.UI.pyramides_origine()[B]), 190, "origine avant réécriture")
  helpers.assertTrue(Rith.def.sauver_sauvegarde(), "sauvegarde réécrite")
  local txt = lire_sav()
  helpers.assertTrue(txt ~= nil, "fichier de sauvegarde lisible")
  helpers.assertTrue(txt:find("origine1=", 1, true) ~= nil, "ligne origine1= écrite")
  helpers.assertTrue(txt:find("origine2=", 1, true) ~= nil, "ligne origine2= écrite")
  Rith.def.nouvelle_partie_humaine()
  helpers.assertEqual(total_etages(Rith.UI.pyramides_origine()[B]), 91, "nouvelle partie : B = 91")
  helpers.assertTrue(Rith.def.charger_sauvegarde(), "relecture de la sauvegarde enrichie")
  local o = Rith.UI.pyramides_origine()
  helpers.assertEqual(total_etages(o[B]), 190, "B = 190 après relecture")
  return helpers.assertEqual(total_etages(o[N]), 91, "N = 91 après relecture")
end))
push(helpers.runTest("origine : pyramide entièrement prise -> déduction par exclusion", function()
  local jeu = Moteur.vide()
  jeu:placer_pyramide(N, 1, 15, ETAGES_BLANCS)
  ecrire_sav(ancienne_sav(jeu))
  helpers.assertTrue(Rith.def.charger_sauvegarde(), "sauvegarde rechargeée")
  local o = Rith.UI.pyramides_origine()
  helpers.assertEqual(total_etages(o[N]), 91, "camp N déduit de ses étages restants")
  return helpers.assertEqual(total_etages(o[B]), 190, "camp B déduit par exclusion")
end))
push(helpers.runTest("origine : les deux pyramides prises -> disposition courante", function()
  ecrire_sav(ancienne_sav(Moteur.vide()))
  helpers.assertTrue(Rith.def.charger_sauvegarde(), "sauvegarde sans pyramide rechargée")
  local o = Rith.UI.pyramides_origine()
  helpers.assertEqual(total_etages(o[B]), 91, "repli : camp B de la disposition courante")
  return helpers.assertEqual(total_etages(o[N]), 190, "repli : camp N de la disposition courante")
end))
push(helpers.runTest("origine : instantané et config d'archive conservent l'origine", function()
  local jeu = Moteur.vide()
  jeu:placer_pyramide(B, 7, 2, ETAGES_NOIRS)
  jeu:placer_pyramide(N, 1, 15, ETAGES_BLANCS)
  jeu:recalculer_hachage()
  ecrire_sav(ancienne_sav(jeu))
  Rith.def.charger_sauvegarde()
  local instantane = Rith.def.exporter()
  Rith.def.nouvelle_partie_humaine()
  helpers.assertTrue(Rith.def.importer(instantane), "instantané restauré")
  helpers.assertEqual(total_etages(Rith.UI.pyramides_origine()[B]), 190, "origine B après annulation")
  local cfg = Rith.def.config_archive()
  helpers.assertTrue(cfg.origine1 ~= nil and cfg.origine2 ~= nil, "config d'archive porte l'origine")
  Rith.def.nouvelle_partie_humaine()
  helpers.assertTrue(Rith.def.rejouer({ }, cfg), "rejeu depuis l'archive")
  helpers.assertEqual(total_etages(Rith.UI.pyramides_origine()[B]), 190, "origine B après rejeu")
  helpers.assertEqual(total_etages(Rith.UI.pyramides_origine()[N]), 91, "origine N après rejeu")
  return Rith.def.nouvelle_partie_humaine()
end))
os.remove(SAV)
if not helpers.report(results) then
  os.exit(1)
end
return print("All tests passed")
