local helpers = require("test.helpers")
local faux = require("test.faux_koreader")
local B = require("bg_ouverture")
local Reglages = B.Reglages
local Historique = require("bg_historique").Historique
local V = require("victoires_ui")
local Moteur = require("ai_rithmomachia")
package.loaded["ui/widget/overlapgroup"] = faux.widget()
package.loaded["ui/widget/iconwidget"] = faux.widget()
package.loaded["ui/geometry"] = {
  new = function(_, o)
    return o or { }
  end
}
package.loaded["ui/gesturerange"] = {
  new = function(_, o)
    return o or { }
  end
}
package.loaded["ui/widget/textboxwidget"].setText = function() end
local BB = package.loaded["ffi/blitbuffer"]
BB.new = function(largeur, hauteur)
  return {
    fill = (function() end),
    getWidth = function()
      return (largeur or 0)
    end,
    getHeight = function()
      return (hauteur or 0)
    end,
    paintCircle = (function() end),
    paintRect = (function() end),
    blitFrom = (function() end),
    free = (function() end),
    setRotation = (function() end)
  }
end
local OBS = {
  reflexions = { }
}
package.loaded["adversaire"] = {
  nouveau = function(opts)
    return {
      opts = opts,
      reflechir = function(self, pos, rappel)
        OBS.reflexions[#OBS.reflexions + 1] = {
          opts = opts,
          pos = pos,
          rappel = rappel
        }
        return true
      end,
      annuler = (function() end),
      fermer = (function() end)
    }
  end
}
local Rithmo = require("board_games_rithmomachia")
local Plateau = Rithmo.Plateau
local def = Rithmo.def
local S = Rithmo.S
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
local DOSSIER = (require("datastorage")):getDataDir()
local SAV = tostring(DOSSIER) .. "/rithmomachia_partie.sav"
local CSAV = tostring(DOSSIER) .. "/rithmomachia_config.sav"
local results = { }
local push
push = function(v)
  results[#results + 1] = v
end
local derniere
derniere = function()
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
local reinit_reglages
reinit_reglages = function()
  local _list_0
  do
    local _accum_0 = { }
    local _len_0 = 1
    for k in pairs(store) do
      _accum_0[_len_0] = k
      _len_0 = _len_0 + 1
    end
    _list_0 = _accum_0
  end
  for _index_0 = 1, #_list_0 do
    local c = _list_0[_index_0]
    store[c] = nil
  end
end
local ecrire_sauvegarde
ecrire_sauvegarde = function(txt)
  os.remove(SAV)
  local f = io.open(SAV, "w")
  if not (f) then
    error("écriture impossible : " .. tostring(SAV))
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
  return (tostring(jeu:exporter()) .. "\ncoups=" .. tostring(opts.coups or 0)) .. ("\ncfg=" .. tostring(opts.machine and 1 or 0) .. "," .. tostring(opts.joueur or 1) .. "," .. tostring(opts.niveau or 5) .. ",100") .. "\nfinie=" .. tostring(opts.finie and 1 or 0)
end
local plateau_init
plateau_init = function()
  local o = setmetatable({
    ges_events = { }
  }, {
    __index = Plateau
  })
  o:init()
  return o
end
local position_case
position_case = function(o, c, r)
  local p = o.disposition.plateau
  return {
    x = p.x + (c - 0.5) * o.u,
    y = p.y + (r - 0.5) * o.u
  }
end
local trouver_bouton
trouver_bouton = function(dlg, motif)
  local _list_0 = dlg.buttons
  for _index_0 = 1, #_list_0 do
    local ligne = _list_0[_index_0]
    for _index_1 = 1, #ligne do
      local b = ligne[_index_1]
      if b.text and b.text:find(motif, 1, true) then
        return b
      end
    end
  end
  return nil
end
push(helpers.runTest("ouverture : sans sauvegarde -> nouvelle partie humaine, aucun dialogue", function()
  os.remove(SAV)
  os.remove(CSAV)
  reinit_reglages()
  reinit_affichages()
  reinit_reflexions()
  local o = plateau_init()
  helpers.assertEqual(#faux.UIManager.affichages, 0, "aucun dialogue ouvert")
  helpers.assertFalse(o.config.machine, "deux joueurs (humain contre humain)")
  helpers.assertEqual(def.coups_joues(), 0, "aucun coup")
  helpers.assertEqual(#OBS.reflexions, 0, "pas de machine")
  helpers.assertEqual(S.jeu.trait, V.NOIR, "les Noirs commencent (référence)")
  helpers.assertFalse(S.jeu:vainqueur(), "partie jouable")
  helpers.assertTrue(S.victoires.bonis, "condition par défaut : bonis")
  return helpers.assertEqual(S.victoires.bonis.seuil, 100, "seuil 100 par défaut")
end))
push(helpers.runTest("ouverture : partie en cours -> reprise directe, machine au trait", function()
  os.remove(CSAV)
  ecrire_sauvegarde(texte_sauvegarde({
    machine = true,
    joueur = 1,
    niveau = 7,
    coups = 4
  }))
  reinit_affichages()
  reinit_reflexions()
  local o = plateau_init()
  helpers.assertEqual(#faux.UIManager.affichages, 0, "aucun dialogue ouvert")
  helpers.assertTrue(o.config.machine, "partie contre machine reprise")
  helpers.assertEqual(o.config.joueur, V.BLANC, "l'humain avait les blancs")
  helpers.assertEqual(o.config.niveau, 7, "niveau repris de la sauvegarde")
  helpers.assertEqual(def.coups_joues(), 4, "compteur de coups repris")
  return helpers.assertEqual(#OBS.reflexions, 1, "la machine se remet à réfléchir")
end))
push(helpers.runTest("ouverture : partie machine où c'est à l'humain -> pas de réflexion", function()
  os.remove(CSAV)
  ecrire_sauvegarde(texte_sauvegarde({
    machine = true,
    joueur = 2,
    niveau = 7,
    coups = 5
  }))
  reinit_affichages()
  reinit_reflexions()
  local o = plateau_init()
  helpers.assertEqual(#faux.UIManager.affichages, 0, "aucun dialogue ouvert")
  helpers.assertTrue(o.config.machine, "partie contre machine reprise")
  helpers.assertEqual(o.config.joueur, V.NOIR, "l'humain avait les noirs (et le trait)")
  helpers.assertEqual(#OBS.reflexions, 0, "c'est au joueur de jouer")
  return helpers.assertFalse(o.machine_reflechit, "pas de réflexion machine")
end))
push(helpers.runTest("ouverture : partie terminée -> nouvelle partie humaine", function()
  os.remove(CSAV)
  ecrire_sauvegarde(texte_sauvegarde({
    machine = true,
    joueur = 2,
    niveau = 9,
    coups = 30,
    finie = true
  }))
  reinit_affichages()
  reinit_reflexions()
  local o = plateau_init()
  helpers.assertEqual(#faux.UIManager.affichages, 0, "aucun dialogue ouvert")
  helpers.assertFalse(o.config.machine, "la partie terminée n'est pas reprise")
  helpers.assertEqual(def.coups_joues(), 0, "nouvelle partie à zéro")
  helpers.assertEqual(#OBS.reflexions, 0, "pas de machine")
  return helpers.assertEqual(S.jeu.trait, V.NOIR, "position initiale")
end))
push(helpers.runTest("ouverture : conditions de victoire mémorisées servent de défaut", function()
  os.remove(SAV)
  os.remove(CSAV)
  reinit_reglages()
  B.Reglages.sauver("rithmomachia", {
    niveau = 8,
    joueur = 2,
    victoires = {
      pyramide = { }
    }
  })
  reinit_affichages()
  local o = plateau_init()
  helpers.assertEqual(#faux.UIManager.affichages, 0, "aucun dialogue")
  helpers.assertTrue(S.victoires.pyramide, "condition mémorisée reprise")
  helpers.assertFalse(S.victoires.bonis, "les conditions par défaut sont remplacées")
  helpers.assertEqual(o.config.niveau, 8, "niveau mémorisé")
  return reinit_reglages()
end))
push(helpers.runTest("ouverture : config de victoire illisible -> défaut {bonis, 100}", function()
  os.remove(SAV)
  os.remove(CSAV)
  reinit_reglages()
  B.Reglages.sauver("rithmomachia", {
    niveau = 4,
    victoires = {
      bonis = {
        seuil = -5
      }
    }
  })
  reinit_affichages()
  local o = plateau_init()
  helpers.assertTrue(S.victoires.bonis, "condition par défaut")
  helpers.assertEqual(S.victoires.bonis.seuil, 100, "seuil par défaut")
  helpers.assertEqual(o.config.niveau, 4, "niveau mémorisé conservé")
  return reinit_reglages()
end))
push(helpers.runTest("fin de partie : sauvegarde marquée finie=1", function()
  os.remove(SAV)
  os.remove(CSAV)
  local o = plateau_init()
  local jeu = Moteur.nouveau({
    victoires = V.defaut(),
    nul_apres = 100
  })
  S.jeu = Moteur.importer((jeu:exporter():gsub("gagnant=", "gagnant=1")))
  o:sauver()
  local txt = lire_fichier(SAV)
  helpers.assertTrue(txt and txt:find("finie=1", 1, true), "marqueur finie=1 écrit")
  return helpers.assertTrue(txt:find("coups=", 1, true), "compteur de coups écrit")
end))
push(helpers.runTest("machine : la réponse rendue est appliquée (coup + sauvegarde)", function()
  os.remove(SAV)
  os.remove(CSAV)
  reinit_reglages()
  reinit_reflexions()
  local o = plateau_init()
  o:ouvrir_nouvelle_partie()
  local valider = trouver_bouton(derniere(), "Valider")
  valider.callback()
  local opts = faux.DialoguePartieCaptures.dernier
  opts.rappel({
    machine = true,
    joueur = 1,
    niveau = 5
  })
  helpers.assertEqual(#OBS.reflexions, 1, "une réflexion lancée")
  local refl = OBS.reflexions[1]
  local coup = refl.pos:coups_complets()[1]
  refl.rappel(coup)
  helpers.assertEqual(def.coups_joues(), 1, "coup machine compté")
  helpers.assertFalse(o.machine_reflechit, "réflexion terminée")
  return helpers.assertTrue(lire_fichier(SAV):find("coups=1", 1, true), "coup sauvegardé")
end))
push(helpers.runTest("bouton : partie avec coups -> ConfirmBox de confirmation modal", function()
  os.remove(SAV)
  os.remove(CSAV)
  reinit_reglages()
  local o = plateau_init()
  def.tap(3, 14)
  def.tap(2, 13)
  helpers.assertEqual(def.coups_joues(), 1, "un coup joué")
  reinit_affichages()
  local n = #faux.DialoguePartieCaptures.tous
  o:ouvrir_nouvelle_partie()
  local d = derniere()
  helpers.assertTrue(d.modal, "ConfirmBox modal")
  helpers.assertEqual(d.text, "Abandonner la partie en cours ?", "texte demandé")
  helpers.assertEqual(#faux.DialoguePartieCaptures.tous, n, "pas de dialogue avant confirmation")
  d.ok_callback()
  local d2 = derniere()
  helpers.assertTrue(d2.modal, "écran des conditions modal")
  helpers.assertEqual(d2.title, "Conditions de victoire", "écran des conditions")
  helpers.assertTrue(S.vsel.bonis, "condition mémorisée pré-cochée")
  return helpers.assertTrue(d2.buttons, "lignes de conditions construites")
end))
push(helpers.runTest("bouton : validation des conditions -> dialogue adversaire modal", function()
  local d = derniere()
  local valider = trouver_bouton(d, "Valider")
  helpers.assertTrue(valider, "bouton Valider présent")
  valider.callback()
  local opts = faux.DialoguePartieCaptures.dernier
  helpers.assertTrue(opts, "dialogue_partie ouvert")
  helpers.assertEqual(opts.titre, "Rithmomachie", "titre du dialogue")
  helpers.assertTrue(opts.machine_possible, "machine possible")
  helpers.assertEqual(type(opts.rappel), "function", "rappel en fonction simple")
  helpers.assertEqual(def.coups_joues(), 1, "partie en cours intacte avant le choix")
  return helpers.assertTrue(S.victoires_attente, "conditions engagées à la validation")
end))
push(helpers.runTest("bouton : sans coup en cours -> pas de confirmation", function()
  os.remove(SAV)
  os.remove(CSAV)
  reinit_reglages()
  local o = plateau_init()
  reinit_affichages()
  o:ouvrir_nouvelle_partie()
  return helpers.assertEqual(derniere().title, "Conditions de victoire", "on va droit à l'écran des conditions")
end))
push(helpers.runTest("dialogue : blancs choisis -> machine joue immédiatement, réglages mémorisés", function()
  os.remove(SAV)
  os.remove(CSAV)
  reinit_reglages()
  reinit_reflexions()
  local o = plateau_init()
  o:ouvrir_nouvelle_partie()
  local valider = trouver_bouton(derniere(), "Valider")
  valider.callback()
  local opts = faux.DialoguePartieCaptures.dernier
  opts.rappel({
    machine = true,
    joueur = 1,
    niveau = 9
  })
  helpers.assertTrue(o.config.machine, "partie contre machine")
  helpers.assertEqual(o.config.joueur, V.BLANC, "humain = blancs")
  helpers.assertEqual(o.config.niveau, 9)
  helpers.assertEqual(def.coups_joues(), 0, "nouvelle partie")
  helpers.assertEqual(#OBS.reflexions, 1, "la machine joue immédiatement")
  local r = B.Reglages.charger("rithmomachia")
  helpers.assertEqual(r.niveau, 9, "niveau mémorisé")
  helpers.assertEqual(r.joueur, 1, "couleur mémorisée")
  helpers.assertTrue(r.victoires and r.victoires.bonis, "conditions mémorisées")
  local txt = lire_fichier(SAV)
  helpers.assertTrue(txt and txt:find("coups=0", 1, true), "sauvegarde de la nouvelle partie")
  return helpers.assertTrue(txt:find("cfg=1,1,9", 1, true), "config écrite dans la sauvegarde")
end))
push(helpers.runTest("dialogue : noirs choisis -> main à l'humain, aucune réflexion", function()
  os.remove(SAV)
  os.remove(CSAV)
  reinit_reglages()
  reinit_reflexions()
  local o = plateau_init()
  o:ouvrir_nouvelle_partie()
  local valider = trouver_bouton(derniere(), "Valider")
  valider.callback()
  local opts = faux.DialoguePartieCaptures.dernier
  opts.rappel({
    machine = true,
    joueur = 2,
    niveau = 4
  })
  helpers.assertTrue(o.config.machine, "partie contre machine")
  helpers.assertEqual(o.config.joueur, V.NOIR, "humain = noirs")
  helpers.assertEqual(#OBS.reflexions, 0, "le trait est aux noirs : c'est à l'humain")
  return helpers.assertEqual(B.Reglages.charger("rithmomachia").joueur, 2, "couleur mémorisée")
end))
push(helpers.runTest("dialogue : deux joueurs -> aucune réflexion machine", function()
  os.remove(SAV)
  os.remove(CSAV)
  reinit_reglages()
  reinit_reflexions()
  local o = plateau_init()
  o:ouvrir_nouvelle_partie()
  local valider = trouver_bouton(derniere(), "Valider")
  valider.callback()
  local opts = faux.DialoguePartieCaptures.dernier
  opts.rappel({
    machine = false,
    joueur = 1,
    niveau = 5
  })
  helpers.assertFalse(o.config.machine, "humain contre humain")
  helpers.assertEqual(#OBS.reflexions, 0, "pas de machine")
  return helpers.assertEqual(def.coups_joues(), 0)
end))
push(helpers.runTest("coup : destination unique -> coup joué, aucun dialogue de choix", function()
  os.remove(SAV)
  os.remove(CSAV)
  reinit_reglages()
  local o = plateau_init()
  local ai = Moteur.vide()
  ai:placer("rond", V.BLANC, 5, 4, 4)
  ai:placer("rond", V.NOIR, 5, 4, 6)
  ai.trait = V.BLANC
  S.jeu, S.coups_joues, S.selection, S.dests = ai, 0, nil, nil
  local p = position_case(o, 4, 4)
  o:onTap(nil, {
    pos = {
      x = p.x,
      y = p.y
    }
  })
  helpers.assertEqual(S.selection[1], 4, "pièce sélectionnée (colonne)")
  helpers.assertEqual(S.selection[2], 4, "pièce sélectionnée (ligne)")
  local p2 = position_case(o, 5, 5)
  o:onTap(nil, {
    pos = {
      x = p2.x,
      y = p2.y
    }
  })
  helpers.assertEqual(S.dialogue_choix, nil, "aucun dialogue de choix")
  helpers.assertEqual(def.coups_joues(), 1, "le coup est joué")
  helpers.assertFalse(S.jeu:piece(4, 6), "la victime a été retirée")
  return helpers.assertTrue(lire_fichier(SAV):find("coups=1", 1, true), "compteur sauvegardé")
end))
push(helpers.runTest("coup : destination ambiguë -> dialogue de choix modal (2 coups + Annuler)", function()
  os.remove(SAV)
  os.remove(CSAV)
  reinit_reglages()
  local o = plateau_init()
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
  S.jeu, S.coups_joues, S.selection, S.dests = ai, 0, nil, nil
  reinit_affichages()
  local p = position_case(o, 3, 3)
  o:onTap(nil, {
    pos = {
      x = p.x,
      y = p.y
    }
  })
  helpers.assertTrue(S.dests, "sélection faite")
  local p2 = position_case(o, 4, 4)
  o:onTap(nil, {
    pos = {
      x = p.x + (4 - 3) * o.u,
      y = p.y + (4 - 3) * o.u
    }
  })
  local d = derniere()
  helpers.assertTrue(d and d.modal, "dialogue de choix modal")
  helpers.assertEqual(#d.buttons, 3, "2 lectures du coup + Annuler")
  return helpers.assertEqual(def.coups_joues(), 0, "rien n'est joué avant le choix")
end))
push(helpers.runTest("source : adopte la base, dialogues modaux, aucun appui long", function()
  local f = io.open("board_games_rithmomachia.moon", "r")
  helpers.assertTrue(f, "fichier source présent")
  local src = f:read("*a")
  f:close()
  helpers.assertTrue(src:find("BasePlateau.etendre def", 1, true), "adopte bg_plateau")
  helpers.assertFalse(src:find(".onHold = =>", 1, true), "plus d'appui long maison")
  helpers.assertTrue(src:find("modal: true", 1, true), "dialogues modaux")
  helpers.assertFalse(src:find("callback: =>", 1, true), "callbacks en ->")
  return helpers.assertTrue(src:find("if res.choix and #res.choix > 0", 1, true), "choix ambigu = liste non vide")
end))
os.remove(SAV)
os.remove(CSAV)
if not helpers.report(results) then
  os.exit(1)
end
return print("All tests passed")
