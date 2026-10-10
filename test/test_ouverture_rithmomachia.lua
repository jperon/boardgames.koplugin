local helpers = require("test.helpers")
local faux = require("test.faux_koreader")
local BB = package.loaded["ffi/blitbuffer"]
local _new_bb = BB.new
BB.new = function(w, h)
  local o = _new_bb(w, h)
  o = o or { }
  o.fill = function() end
  o.paintRect = function() end
  o.paintCircle = function() end
  o.blitFrom = function() end
  o.free = function() end
  o.getWidth = function()
    return w
  end
  o.getHeight = function()
    return h
  end
  return o
end
local TW = package.loaded["ui/widget/textwidget"]
TW.setText = function(self, txt)
  self.text = txt
end
local V = require("victoires_ui")
local Moteur = require("ai_rithmomachia")
local BG = require("bg_ouverture")
local OBS = {
  reflexions = { }
}
package.loaded["adversaire"] = {
  nouveau = function(opts)
    return {
      reflechir = function(jeu, rappel)
        OBS.reflexions[#OBS.reflexions + 1] = opts
      end,
      annuler = function()
        return true
      end,
      fermer = function()
        return true
      end
    }
  end
}
local Rithmo = require("board_games_rithmomachia")
local Plateau = Rithmo.Plateau
local results = { }
local push
push = function(v)
  results[#results + 1] = v
end
local dernieraffiche
dernieraffiche = function()
  return faux.UIManager.affichages[#faux.UIManager.affichages]
end
local reinit_affichages
reinit_affichages = function()
  faux.UIManager.affichages = { }
  faux.UIManager.fermetures = { }
end
local reinit_reflexions
reinit_reflexions = function()
  OBS.reflexions = { }
end
local SAUV = "/tmp/bg_test_rithmo_partie.sav"
local STORE = { }
BG.Reglages.data_dir = "/tmp/bg_test_rithmo_reglages"
BG.Reglages.new_settings = function(chemin)
  local data = STORE[chemin]
  if not (data) then
    data = { }
    STORE[chemin] = data
  end
  return {
    readSetting = function(_, cle)
      return data[cle]
    end,
    saveSetting = function(_, cle, v)
      data[cle] = v
    end,
    flush = function()
      return true
    end,
    close = function()
      return true
    end
  }
end
local reinit_reglages
reinit_reglages = function()
  local _list_0
  do
    local _accum_0 = { }
    local _len_0 = 1
    for k in pairs(STORE) do
      _accum_0[_len_0] = k
      _len_0 = _len_0 + 1
    end
    _list_0 = _accum_0
  end
  for _index_0 = 1, #_list_0 do
    local c = _list_0[_index_0]
    STORE[c] = nil
  end
end
local ecrire_sauvegarde
ecrire_sauvegarde = function(txt)
  os.remove(SAUV)
  local f = io.open(SAUV, "w")
  if not (f) then
    error("écriture impossible : " .. tostring(SAUV))
  end
  f:write(txt)
  return f:close()
end
local lire_fichier
lire_fichier = function(chemin)
  local f = io.open(chemin, "r")
  if not (f) then
    return nil
  end
  local txt = f:read("*a")
  f:close()
  return txt
end
local texte_sauvegarde
texte_sauvegarde = function(opts)
  opts = opts or { }
  local jeu = opts.jeu or Moteur.nouveau({
    victoires = opts.victoires or V.defaut(),
    nul_apres = 100
  })
  return (tostring(jeu:exporter()) .. "\ncfg=" .. tostring(opts.machine and 1 or 0) .. "," .. tostring(opts.joueur or 1) .. "," .. tostring(opts.niveau or 5) .. ",100") .. "\ncoups=" .. tostring(opts.coups or 0) .. "\nfinie=" .. tostring(opts.finie and 1 or 0)
end
local nouveau_plateau
nouveau_plateau = function()
  local p = setmetatable({
    ges_events = { },
    chemin_sauvegarde = SAUV
  }, {
    __index = Plateau
  })
  p:init()
  return p
end
push(helpers.runTest("ouverture : sans sauvegarde -> nouvelle partie humaine, aucun dialogue", function()
  os.remove(SAUV)
  reinit_reglages()
  reinit_affichages()
  reinit_reflexions()
  local p = nouveau_plateau()
  helpers.assertEqual(#faux.UIManager.affichages, 0, "aucun dialogue ouvert")
  helpers.assertFalse(p.machine, "deux joueurs (humain contre humain)")
  helpers.assertEqual(p.coups_joues, 0, "aucun coup")
  helpers.assertEqual(#OBS.reflexions, 0, "pas de machine")
  helpers.assertEqual(p.jeu.trait, V.NOIR, "les Noirs commencent (référence)")
  helpers.assertFalse(p.jeu:vainqueur(), "partie jouable")
  helpers.assertTrue(p.victoires.bonis, "condition par défaut : bonis")
  helpers.assertEqual(p.victoires.bonis.seuil, 100, "seuil 100 par défaut")
  return helpers.assertEqual(V.compter(p.victoires), 1, "une seule condition par défaut")
end))
push(helpers.runTest("ouverture : partie en cours -> reprise directe, aucun dialogue", function()
  ecrire_sauvegarde(texte_sauvegarde({
    machine = true,
    joueur = 1,
    niveau = 7,
    coups = 4
  }))
  reinit_affichages()
  reinit_reflexions()
  local p = nouveau_plateau()
  helpers.assertEqual(#faux.UIManager.affichages, 0, "aucun dialogue ouvert")
  helpers.assertTrue(p.machine, "partie contre machine reprise")
  helpers.assertEqual(p.couleur_humain, V.BLANC, "l'humain avait les blancs")
  helpers.assertEqual(p.niveau, 7, "niveau repris de la sauvegarde")
  helpers.assertEqual(p.coups_joues, 4, "compteur de coups repris")
  helpers.assertTrue(p.adversaire, "adversaire préparé")
  helpers.assertTrue(p.reflexion, "la machine se remet à réfléchir")
  helpers.assertEqual(#OBS.reflexions, 1, "un appel de réflexion machine")
  helpers.assertTrue(p.victoires.bonis, "conditions de victoire de la partie")
  return helpers.assertEqual(p.nul_apres, 100, "règle du nul reprise")
end))
push(helpers.runTest("ouverture : partie contre machine où c'est à l'humain -> pas de réflexion", function()
  ecrire_sauvegarde(texte_sauvegarde({
    machine = true,
    joueur = 2,
    niveau = 7,
    coups = 5
  }))
  reinit_affichages()
  reinit_reflexions()
  local p = nouveau_plateau()
  helpers.assertEqual(#faux.UIManager.affichages, 0, "aucun dialogue ouvert")
  helpers.assertTrue(p.machine, "partie contre machine reprise")
  helpers.assertEqual(p.couleur_humain, V.NOIR, "l'humain avait les noirs (et le trait)")
  helpers.assertEqual(#OBS.reflexions, 0, "c'est au joueur de jouer")
  return helpers.assertFalse(p.reflexion, "pas de réflexion machine")
end))
push(helpers.runTest("ouverture : partie terminée -> nouvelle partie humaine, aucun dialogue", function()
  ecrire_sauvegarde(texte_sauvegarde({
    machine = true,
    joueur = 2,
    niveau = 9,
    coups = 30,
    finie = true
  }))
  reinit_affichages()
  reinit_reflexions()
  local p = nouveau_plateau()
  helpers.assertEqual(#faux.UIManager.affichages, 0, "aucun dialogue ouvert")
  helpers.assertFalse(p.machine, "la partie terminée n'est pas reprise")
  helpers.assertEqual(p.coups_joues, 0, "nouvelle partie à zéro")
  helpers.assertEqual(#OBS.reflexions, 0, "pas de machine")
  return helpers.assertEqual(p.jeu.trait, V.NOIR, "position initiale")
end))
push(helpers.runTest("ouverture : conditions de victoire mémorisées servent de défaut", function()
  os.remove(SAUV)
  reinit_reglages()
  BG.Reglages.sauver("rithmomachia", {
    niveau = 8,
    joueur = 2,
    victoires = {
      pyramide = { }
    }
  })
  reinit_affichages()
  local p = nouveau_plateau()
  helpers.assertEqual(#faux.UIManager.affichages, 0, "aucun dialogue")
  helpers.assertTrue(p.victoires.pyramide, "condition mémorisée reprise")
  helpers.assertFalse(p.victoires.bonis, "les conditions par défaut sont remplacées")
  helpers.assertEqual(p.niveau, 8, "niveau mémorisé")
  return reinit_reglages()
end))
push(helpers.runTest("ouverture : config de victoire illisible -> défaut {bonis, 100}", function()
  os.remove(SAUV)
  reinit_reglages()
  BG.Reglages.sauver("rithmomachia", {
    niveau = 4,
    victoires = {
      bonis = {
        seuil = -5
      }
    }
  })
  reinit_affichages()
  local p = nouveau_plateau()
  helpers.assertTrue(p.victoires.bonis, "condition par défaut")
  helpers.assertEqual(p.victoires.bonis.seuil, 100, "seuil par défaut")
  helpers.assertEqual(p.niveau, 4, "niveau mémorisé conservé")
  return reinit_reglages()
end))
push(helpers.runTest("fin de partie : sauvegarde marquée finie=1", function()
  local jeu = Moteur.nouveau({
    victoires = V.defaut(),
    nul_apres = 100
  })
  local termine = Moteur.importer((jeu:exporter():gsub("gagnant=", "gagnant=1")))
  helpers.assertEqual(termine:vainqueur(), 1, "partie gagnante importée")
  ecrire_sauvegarde(tostring(termine:exporter()) .. "\ncfg=0,1,5,100\ncoups=20\nfinie=0")
  reinit_affichages()
  local p = nouveau_plateau()
  helpers.assertFalse(p.machine, "partie terminée non reprise")
  p.jeu = termine
  p:sauver()
  local txt = lire_fichier(SAUV)
  helpers.assertTrue(txt and txt:find("finie=1", 1, true), "marqueur finie=1 écrit")
  return helpers.assertTrue(txt:find("coups=", 1, true), "compteur de coups écrit")
end))
push(helpers.runTest("bouton : partie avec coups -> ConfirmBox de confirmation modal", function()
  ecrire_sauvegarde(texte_sauvegarde({
    machine = false,
    joueur = 1,
    niveau = 5,
    coups = 2
  }))
  reinit_affichages()
  reinit_reflexions()
  local p = nouveau_plateau()
  p:nouvelle_partie()
  helpers.assertEqual(#faux.UIManager.affichages, 1, "seule la confirmation s'ouvre")
  local d = dernieraffiche()
  helpers.assertTrue(d.modal, "ConfirmBox modal")
  helpers.assertEqual(d.text, "Abandonner la partie en cours ?", "texte demandé")
  return helpers.assertTrue(d.ok_callback, "bouton Oui branché")
end))
push(helpers.runTest("bouton : confirmation OK -> écran des conditions modal", function()
  reinit_affichages()
  local p = nouveau_plateau()
  p:nouvelle_partie()
  dernieraffiche():ok_callback()
  helpers.assertEqual(#faux.UIManager.affichages, 2, "écran des conditions ouvert ensuite")
  local d = dernieraffiche()
  helpers.assertTrue(d.modal, "ButtonDialog modal")
  helpers.assertEqual(d.title, "Conditions de victoire", "écran des conditions")
  helpers.assertTrue(p.vsel.bonis, "condition mémorisée pré-cochée")
  return helpers.assertTrue(d.buttons, "lignes de conditions construites")
end))
push(helpers.runTest("bouton : validation des conditions -> dialogue adversaire modal", function()
  reinit_affichages()
  local p = nouveau_plateau()
  p:nouvelle_partie()
  dernieraffiche():ok_callback()
  p:valider_victoires()
  local opts = faux.DialoguePartieCaptures.dernier
  helpers.assertTrue(opts, "dialogue_partie ouvert")
  helpers.assertEqual(opts.titre, "Rithmomachie", "titre du dialogue (tel quel)")
  helpers.assertTrue(opts.machine_possible, "machine possible (IA interne)")
  helpers.assertEqual(type(opts.rappel), "function", "rappel en fonction simple")
  helpers.assertEqual(p.coups_joues, 2, "partie en cours intacte avant le choix")
  return helpers.assertTrue(p.victoires_attente, "conditions engagées à la validation")
end))
push(helpers.runTest("bouton : sans coup en cours -> pas de confirmation", function()
  os.remove(SAUV)
  reinit_affichages()
  local p = nouveau_plateau()
  p:nouvelle_partie()
  helpers.assertEqual(#faux.UIManager.affichages, 1, "on va droit à l'écran des conditions")
  return helpers.assertEqual(dernieraffiche().title, "Conditions de victoire")
end))
push(helpers.runTest("dialogue : blancs choisis -> machine joue immédiatement, réglages mémorisés", function()
  os.remove(SAUV)
  reinit_reglages()
  reinit_affichages()
  reinit_reflexions()
  local p = nouveau_plateau()
  p:nouvelle_partie()
  p:valider_victoires()
  local opts = faux.DialoguePartieCaptures.dernier
  helpers.assertTrue(opts, "dialogue_partie ouvert")
  helpers.assertEqual(opts.titre, "Rithmomachie", "titre du dialogue")
  opts.rappel({
    machine = true,
    joueur = 1,
    niveau = 9
  })
  helpers.assertTrue(p.machine, "partie contre machine")
  helpers.assertEqual(p.couleur_humain, V.BLANC, "humain = blancs")
  helpers.assertEqual(p.niveau, 9)
  helpers.assertEqual(p.coups_joues, 0, "nouvelle partie")
  helpers.assertEqual(#OBS.reflexions, 1, "la machine joue immédiatement")
  local r = BG.Reglages.charger("rithmomachia")
  helpers.assertEqual(r.niveau, 9, "niveau mémorisé")
  helpers.assertEqual(r.joueur, 1, "couleur mémorisée")
  helpers.assertTrue(r.victoires and r.victoires.bonis, "conditions mémorisées")
  local txt = lire_fichier(SAUV)
  helpers.assertTrue(txt and txt:find("coups=0", 1, true), "sauvegarde de la nouvelle partie")
  return helpers.assertTrue(txt:find("cfg=1,1,9", 1, true), "config écrite dans la sauvegarde")
end))
push(helpers.runTest("dialogue : noirs choisis -> main à l'humain, aucune réflexion", function()
  os.remove(SAUV)
  reinit_reglages()
  reinit_affichages()
  reinit_reflexions()
  local p = nouveau_plateau()
  p:nouvelle_partie()
  p:valider_victoires()
  local opts = faux.DialoguePartieCaptures.dernier
  opts.rappel({
    machine = true,
    joueur = 2,
    niveau = 4
  })
  helpers.assertTrue(p.machine, "partie contre machine")
  helpers.assertEqual(p.couleur_humain, V.NOIR, "humain = noirs")
  helpers.assertEqual(#OBS.reflexions, 0, "le trait est aux noirs : c'est à l'humain")
  return helpers.assertEqual(BG.Reglages.charger("rithmomachia").joueur, 2, "couleur mémorisée")
end))
push(helpers.runTest("dialogue : deux joueurs -> aucune réflexion machine", function()
  os.remove(SAUV)
  reinit_reglages()
  reinit_affichages()
  reinit_reflexions()
  local p = nouveau_plateau()
  p:nouvelle_partie()
  p:valider_victoires()
  local opts = faux.DialoguePartieCaptures.dernier
  helpers.assertTrue(opts, "dialogue_partie ouvert")
  opts.rappel({
    machine = false,
    joueur = 1,
    niveau = 5
  })
  helpers.assertFalse(p.machine, "humain contre humain")
  helpers.assertEqual(#OBS.reflexions, 0, "pas de machine")
  return helpers.assertEqual(p.coups_joues, 0)
end))
push(helpers.runTest("coup : destination unique -> coup joué, aucun dialogue de choix", function()
  os.remove(SAUV)
  reinit_reglages()
  reinit_affichages()
  local p = nouveau_plateau()
  p:onTap(nil, {
    pos = {
      x = 125,
      y = 625
    }
  })
  helpers.assertEqual(p.selection[1], 3, "pièce sélectionnée (colonne)")
  helpers.assertEqual(p.selection[2], 13, "pièce sélectionnée (ligne)")
  helpers.assertEqual(#p.dests, 2, "deux destinations (diagonales)")
  p:onTap(nil, {
    pos = {
      x = 175,
      y = 575
    }
  })
  helpers.assertEqual(p.dialogue_choix, nil, "aucun dialogue de choix")
  helpers.assertEqual(p.coups_joues, 1, "le coup est joué")
  helpers.assertTrue(p.jeu:piece(4, 12), "la pièce est arrivée")
  helpers.assertFalse(p.jeu:piece(3, 13), "la case de départ est vide")
  return helpers.assertTrue(lire_fichier(SAUV):find("coups=1", 1, true), "compteur sauvegardé")
end))
push(helpers.runTest("coup : destination ambiguë -> dialogue de choix modal (2 coups + Annuler)", function()
  reinit_affichages()
  local p = nouveau_plateau()
  local ai = Moteur.vide()
  ai:placer_pyramide(V.BLANC, 3, 3, {
    {
      forme = "rond",
      valeur = 16
    },
    {
      forme = "rond",
      valeur = 52
    }
  })
  ai:placer_pyramide(V.NOIR, 5, 5, {
    {
      forme = "rond",
      valeur = 16
    },
    {
      forme = "carre",
      valeur = 36
    }
  })
  ai.trait = V.BLANC
  p.jeu = ai
  p.coups_joues = 0
  p:onTap(nil, {
    pos = {
      x = 125,
      y = 125
    }
  })
  helpers.assertTrue(p.dests, "sélection faite")
  p:onTap(nil, {
    pos = {
      x = 175,
      y = 175
    }
  })
  local d = dernieraffiche()
  helpers.assertTrue(d.modal, "dialogue de choix modal")
  helpers.assertEqual(#d.buttons, 3, "2 lectures du coup + Annuler")
  return helpers.assertEqual(p.coups_joues, 0, "rien n'est joué avant le choix")
end))
push(helpers.runTest("source : bouton présent, appui long supprimé, rappels en ->", function()
  local f = io.open("board_games_rithmomachia.moon", "r")
  helpers.assertTrue(f, "fichier source présent")
  local src = f:read("*a")
  f:close()
  helpers.assertFalse(src:find(".onHold = =>", 1, true), "l'appui long (remise à zéro) est supprimé")
  helpers.assertTrue(src:find(".nouvelle_partie = =>", 1, true), "méthode du bouton définie")
  helpers.assertTrue(src:find("rappel: -> @nouvelle_partie!", 1, true), "rappel du bouton en ->")
  helpers.assertTrue(src:find("Abandonner la partie en cours ?", 1, true), "texte de confirmation")
  helpers.assertTrue(src:find("texte: \"Nouvelle partie…\"", 1, true), "libellé du bouton")
  helpers.assertTrue(src:find("modal: true", 1, true), "dialogues modaux")
  helpers.assertFalse(src:find("rappel: (cfg) =>", 1, true), "rappel dialogue en ->")
  helpers.assertTrue(src:find("rappel: (cfg) ->", 1, true), "rappel dialogue en -> (existant)")
  return helpers.assertTrue(src:find("if res.choix and #res.choix > 0", 1, true), "choix ambigu = liste de coups non vide")
end))
os.remove(SAUV)
if not helpers.report(results) then
  os.exit(1)
end
return print("All tests passed")
