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
    setRotation = (function() end),
    rotatedCopy = function(self, deg)
      return {
        getWidth = (function(self)
          return self._l
        end),
        getHeight = (function(self)
          return self._h
        end),
        _l = self:getWidth(),
        _h = self:getHeight(),
        free = (function() end),
        blitFrom = (function() end)
      }
    end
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
  B.Reglages.sauver("rithmomachia", {
    un_joueur = true,
    couleur = "blancs",
    niveau = 5
  })
  o:ouvrir_nouvelle_partie()
  local valider = trouver_bouton(derniere(), "Valider")
  valider.callback()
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
  local departs = { }
  o.demarrer_partie = function(self, cfg)
    departs[#departs + 1] = cfg
  end
  o:ouvrir_nouvelle_partie()
  local d = derniere()
  helpers.assertTrue(d.modal, "ConfirmBox modal")
  helpers.assertEqual(d.text, "Abandonner la partie en cours ?", "texte demandé")
  helpers.assertEqual(#departs, 0, "rien ne démarre avant confirmation")
  d.ok_callback()
  local d2 = derniere()
  helpers.assertTrue(d2.modal, "écran des conditions modal")
  helpers.assertEqual(d2.title, "Conditions de victoire", "écran des conditions")
  helpers.assertTrue(S.vsel.bonis, "condition mémorisée pré-cochée")
  helpers.assertTrue(d2.buttons, "lignes de conditions construites")
  return helpers.assertEqual(#departs, 0, "le hook retarde le démarrage")
end))
push(helpers.runTest("bouton : validation des conditions -> la partie démarre", function()
  local d = derniere()
  local valider = trouver_bouton(d, "Valider")
  helpers.assertTrue(valider, "bouton Valider présent")
  valider.callback()
  helpers.assertEqual(def.coups_joues(), 1, "partie en cours intacte avant le choix")
  return helpers.assertTrue(S.victoires_attente, "conditions engagées à la validation")
end))
push(helpers.runTest("bouton : sans coup en cours -> pas de confirmation", function()
  os.remove(SAV)
  os.remove(CSAV)
  reinit_reglages()
  local o = plateau_init()
  reinit_affichages()
  local departs = { }
  o.demarrer_partie = function(self, cfg)
    departs[#departs + 1] = cfg
  end
  o:ouvrir_nouvelle_partie()
  helpers.assertEqual(derniere().title, "Conditions de victoire", "on va droit à l'écran des conditions");
  (trouver_bouton(derniere(), "Valider")).callback()
  return helpers.assertEqual(#departs, 1, "la partie démarre après validation")
end))
push(helpers.runTest("réglages : un joueur + blancs + niveau 9 -> la machine joue", function()
  os.remove(SAV)
  os.remove(CSAV)
  reinit_reglages()
  reinit_reflexions()
  local o = plateau_init()
  B.Reglages.sauver("rithmomachia", {
    un_joueur = true,
    couleur = "blancs",
    niveau = 9
  })
  local departs = { }
  o.demarrer_partie = function(self, cfg)
    departs[#departs + 1] = cfg
  end
  o:ouvrir_nouvelle_partie();
  (trouver_bouton(derniere(), "Valider")).callback()
  helpers.assertEqual(#departs, 1, "démarrage via le hook")
  local cfg = departs[1]
  helpers.assertEqual(cfg.machine, true, "contre la machine")
  helpers.assertEqual(cfg.joueur, V.BLANC, "humain = blancs")
  helpers.assertEqual(cfg.niveau, 9, "niveau mémorisé")
  return reinit_reglages()
end))
push(helpers.runTest("réglages : un joueur + noirs -> main à l'humain, aucune réflexion", function()
  os.remove(SAV)
  os.remove(CSAV)
  reinit_reglages()
  reinit_reflexions()
  local o = plateau_init()
  B.Reglages.sauver("rithmomachia", {
    un_joueur = true,
    couleur = "noirs",
    niveau = 4
  })
  local departs = { }
  o.demarrer_partie = function(self, cfg)
    departs[#departs + 1] = cfg
  end
  o:ouvrir_nouvelle_partie();
  (trouver_bouton(derniere(), "Valider")).callback()
  local cfg = departs[1]
  helpers.assertEqual(cfg.machine, true, "contre la machine")
  helpers.assertEqual(cfg.joueur, V.NOIR, "humain = noirs")
  return reinit_reglages()
end))
push(helpers.runTest("réglages : deux joueurs -> le jeu démarre, conditions mémorisées", function()
  os.remove(SAV)
  os.remove(CSAV)
  reinit_reglages()
  reinit_reflexions()
  local o = plateau_init()
  B.Reglages.sauver("rithmomachia", {
    un_joueur = false,
    couleur = "blancs",
    niveau = 5
  })
  local departs = { }
  o.demarrer_partie = function(self, cfg)
    departs[#departs + 1] = cfg
  end
  o:ouvrir_nouvelle_partie();
  (trouver_bouton(derniere(), "Valider")).callback()
  local cfg = departs[1]
  helpers.assertEqual(cfg.machine, false, "humain contre humain")
  helpers.assertEqual(cfg.joueur, V.BLANC)
  return reinit_reglages()
end))
local tap_case
tap_case = function(o, c, r)
  local p = position_case(o, c, r)
  return o:onTap(nil, {
    pos = {
      x = p.x,
      y = p.y
    }
  })
end
local poser_position
poser_position = function(ai)
  S.jeu, S.coups_joues, S.selection, S.dests = ai, 0, nil, nil
  S.journal, S.capture_apres, S.capture_avant = { }, nil, nil
  S.reserve_selection, S.message = nil, ""
  return ai
end
local position_sans_capture
position_sans_capture = function()
  local ai = Moteur.vide()
  ai:placer("rond", V.BLANC, 5, 4, 4)
  ai:placer("rond", V.NOIR, 3, 4, 12)
  ai.trait = V.BLANC
  return poser_position(ai)
end
local position_capture
position_capture = function()
  local ai = Moteur.vide()
  ai:placer("rond", V.BLANC, 5, 4, 4)
  ai:placer("rond", V.NOIR, 5, 4, 6)
  ai.trait = V.BLANC
  return poser_position(ai)
end
local position_deux_victimes
position_deux_victimes = function()
  local ai = Moteur.vide()
  ai:placer("rond", V.BLANC, 5, 4, 4)
  ai:placer("rond", V.NOIR, 5, 4, 6)
  ai:placer("rond", V.NOIR, 5, 6, 6)
  ai.trait = V.BLANC
  return poser_position(ai)
end
local position_pyramide
position_pyramide = function()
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
  return poser_position(ai)
end
local position_capture_avant
position_capture_avant = function()
  local ai = Moteur.vide()
  ai:placer("rond", V.BLANC, 5, 4, 4)
  ai:placer("rond", V.NOIR, 5, 5, 5)
  ai:placer("rond", V.NOIR, 5, 7, 7)
  ai.trait = V.BLANC
  return poser_position(ai)
end
push(helpers.runTest("coup : mouvement sans capture possible -> coup joué directement", function()
  os.remove(SAV)
  os.remove(CSAV)
  reinit_reglages()
  local o = plateau_init()
  position_sans_capture()
  reinit_affichages()
  tap_case(o, 4, 4)
  helpers.assertEqual(S.selection[1], 4, "pièce sélectionnée (colonne)")
  helpers.assertEqual(S.selection[2], 4, "pièce sélectionnée (ligne)")
  tap_case(o, 5, 5)
  helpers.assertEqual(S.capture_apres, nil, "aucune phase de capture")
  helpers.assertEqual(#faux.UIManager.affichages, 0, "aucun dialogue de choix")
  helpers.assertEqual(def.coups_joues(), 1, "le coup est joué")
  helpers.assertEqual(S.journal[1], "e4d5", "journal du coup")
  return helpers.assertTrue(lire_fichier(SAV):find("coups=1", 1, true), "compteur sauvegardé")
end))
push(helpers.runTest("coup : capture possible -> phase de capture après, aucune capture automatique", function()
  os.remove(SAV)
  os.remove(CSAV)
  reinit_reglages()
  local o = plateau_init()
  local ai = position_capture()
  reinit_affichages()
  tap_case(o, 4, 4)
  tap_case(o, 5, 5)
  helpers.assertTrue(S.capture_apres, "phase de capture après le mouvement")
  helpers.assertEqual(#S.capture_apres.options, 1, "une victime possible")
  helpers.assertEqual(S.selection[1], 5, "la pièce est montrée sur l'arrivée")
  helpers.assertEqual(#faux.UIManager.affichages, 0, "aucune liste de choix de coups")
  helpers.assertEqual(def.coups_joues(), 0, "rien n'est joué sans validation")
  helpers.assertTrue(ai:piece(4, 6), "aucune capture automatique")
  tap_case(o, 4, 6)
  helpers.assertTrue(S.capture_apres.choisies["4,6"] ~= nil, "victime retenue")
  tap_case(o, 4, 6)
  helpers.assertEqual(S.capture_apres.choisies["4,6"], nil, "victime retirée")
  helpers.assertEqual(def.coups_joues(), 0, "toujours rien de joué")
  tap_case(o, 4, 6)
  tap_case(o, 5, 5)
  helpers.assertEqual(def.coups_joues(), 1, "coup joué")
  helpers.assertEqual(S.journal[1], "e4d5xe6", "journal avec la victime choisie")
  helpers.assertFalse(S.jeu:piece(4, 6), "la victime choisie est retirée")
  helpers.assertEqual(S.capture_apres, nil, "phase terminée")
  return helpers.assertTrue(lire_fichier(SAV):find("coups=1", 1, true), "coup sauvegardé")
end))
push(helpers.runTest("coup : validation sans victime -> coup sans capture", function()
  os.remove(SAV)
  os.remove(CSAV)
  reinit_reglages()
  local o = plateau_init()
  local ai = position_capture()
  tap_case(o, 4, 4)
  tap_case(o, 5, 5)
  tap_case(o, 5, 5)
  helpers.assertEqual(def.coups_joues(), 1, "coup joué")
  helpers.assertEqual(S.journal[1], "e4d5", "journal sans victime")
  helpers.assertTrue(ai:piece(4, 6), "la victime épargnée reste sur le plateau")
  return helpers.assertEqual(#S.jeu.reserve[V.BLANC], 0, "réserve intacte")
end))
push(helpers.runTest("coup : victimes multiples -> seules les cochées sont prises", function()
  os.remove(SAV)
  os.remove(CSAV)
  reinit_reglages()
  local o = plateau_init()
  local ai = position_deux_victimes()
  reinit_affichages()
  tap_case(o, 4, 4)
  tap_case(o, 5, 5)
  helpers.assertTrue(S.capture_apres, "phase de capture après le mouvement")
  helpers.assertEqual(#S.capture_apres.options, 2, "deux victimes possibles")
  helpers.assertEqual(#faux.UIManager.affichages, 0, "aucune liste de choix de coups")
  tap_case(o, 4, 6)
  tap_case(o, 5, 5)
  helpers.assertEqual(def.coups_joues(), 1, "coup joué")
  helpers.assertEqual(S.journal[1], "e4d5xe6", "journal : une seule victime")
  helpers.assertFalse(S.jeu:piece(4, 6), "la victime cochée est retirée")
  helpers.assertTrue(S.jeu:piece(6, 6), "l'autre victime reste sur le plateau")
  helpers.assertEqual(#S.jeu.reserve[V.BLANC], 1, "une seule victime en réserve")
  return helpers.assertTrue(lire_fichier(SAV):find("coups=1", 1, true), "coup sauvegardé")
end))
push(helpers.runTest("coup : pyramide victime -> dialogue de capture modal (bloc / étage / Annuler)", function()
  os.remove(SAV)
  os.remove(CSAV)
  reinit_reglages()
  local o = plateau_init()
  position_pyramide()
  reinit_affichages()
  tap_case(o, 3, 3)
  helpers.assertTrue(S.dests, "sélection faite")
  tap_case(o, 4, 4)
  helpers.assertTrue(S.capture_apres, "phase de capture après le mouvement")
  helpers.assertEqual(#S.capture_apres.options, 2, "bloc et étage")
  tap_case(o, 5, 5)
  local d = derniere()
  helpers.assertTrue(d and d.modal, "dialogue de capture modal")
  helpers.assertEqual(d.title, "Choix de capture", "titre du dialogue")
  helpers.assertEqual(#d.buttons, 3, "bloc + étage + Annuler")
  helpers.assertEqual(def.coups_joues(), 0, "rien n'est joué avant le choix");
  (trouver_bouton(d, "Annuler")).callback()
  helpers.assertEqual(S.capture_apres.choisies["5,5"], nil, "annulation : rien de retenu")
  reinit_affichages()
  tap_case(o, 5, 5);
  (trouver_bouton(derniere(), "l'étage")).callback()
  local choisie = S.capture_apres.choisies["5,5"]
  helpers.assertTrue(choisie and choisie.etage, "étage retenu")
  helpers.assertEqual(def.coups_joues(), 0, "la coche ne joue rien")
  tap_case(o, 4, 4)
  helpers.assertEqual(def.coups_joues(), 1, "coup joué")
  helpers.assertEqual(S.journal[1], "f3e4xd5:1", "journal avec l'étage capturé")
  return helpers.assertEqual(#S.jeu.reserve[V.BLANC], 1, "l'étage entre en réserve")
end))
push(helpers.runTest("coup : capture avant + capture après -> un seul coup, une seule annulation", function()
  os.remove(SAV)
  os.remove(CSAV)
  reinit_reglages()
  local o = plateau_init()
  local ai = position_capture_avant()
  reinit_affichages()
  local avant = o.historique:taille()
  tap_case(o, 4, 4)
  helpers.assertTrue(S.capture_avant, "phase de capture avant le mouvement")
  helpers.assertEqual(#S.capture_avant.options, 1, "une victime avant menacée")
  tap_case(o, 5, 5)
  helpers.assertTrue(S.capture_avant.choisies["5,5"] ~= nil, "victime avant cochée")
  helpers.assertEqual(def.coups_joues(), 0, "rien n'est joué avant validation")
  tap_case(o, 4, 4)
  helpers.assertEqual(tostring(S.capture_avant.relais[1]) .. "," .. tostring(S.capture_avant.relais[2]), "5,5", "relais")
  helpers.assertEqual(o.historique:taille(), avant, "aucun instantané avant le coup")
  tap_case(o, 6, 6)
  helpers.assertTrue(S.capture_apres, "phase de capture après")
  helpers.assertEqual(o.historique:taille(), avant, "aucun instantané avant validation")
  tap_case(o, 7, 7)
  tap_case(o, 6, 6)
  helpers.assertEqual(def.coups_joues(), 1, "un seul coup pour les deux captures")
  helpers.assertEqual(S.journal[1], "e4xd5>d5c6xb7", "journal : avant + relais + après")
  helpers.assertTrue(lire_fichier(SAV):find("coups=1", 1, true), "coup sauvegardé")
  helpers.assertEqual(o.historique:taille(), avant + 1, "un seul instantané pour le coup")
  helpers.assertFalse(ai:piece(5, 5), "victime avant retirée")
  helpers.assertFalse(ai:piece(7, 7), "victime après retirée")
  helpers.assertEqual(ai:piece(6, 6).valeur, 5, "la pièce est arrivée en (6,6)")
  helpers.assertEqual(#ai.reserve[V.BLANC], 2, "les deux victimes en réserve")
  o:annuler()
  helpers.assertEqual(#S.journal, 0, "journal vidé par l'annulation")
  helpers.assertEqual(def.coups_joues(), 0, "aucun coup joué")
  helpers.assertTrue(S.jeu:piece(5, 5), "victime avant restaurée")
  helpers.assertTrue(S.jeu:piece(7, 7), "victime après restaurée")
  helpers.assertTrue(S.jeu:piece(4, 4), "la pièce est revenue au départ")
  return helpers.assertEqual(#S.jeu.reserve[V.BLANC], 0, "réserve vidée")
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
  helpers.assertTrue(src:find("tap_capture_apres", 1, true), "phase de capture après le mouvement")
  helpers.assertTrue(src:find("jeu\\captures_apres", 1, true), "victimes demandées au moteur")
  return helpers.assertFalse(src:find("conseil_destination S.dests", 1, true), "plus de liste de coups pour une destination")
end))
os.remove(SAV)
os.remove(CSAV)
if not helpers.report(results) then
  os.exit(1)
end
return print("All tests passed")
