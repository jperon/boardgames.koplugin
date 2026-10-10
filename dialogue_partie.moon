-- dialogue_partie.moon
-- Dialogue commun de nouvelle partie : adversaire (humain/machine), couleur
-- (blancs/noirs/aléatoire), niveau (1..10) pour une partie contre la machine.
--
-- Usage :
--   require("dialogue_partie").ouvrir {
--     titre: "Échecs", niveau: 5, machine_possible: true,
--     rappel: (cfg) -> ...
--   }
--   cfg = {machine: vrai|faux, joueur: 1|2, niveau: 1..10}
--   -- joueur = couleur de l'humain (1 = blancs/premier, 2 = noirs/second) ;
--   -- « aléatoire » est résolu avant le rappel.
--   -- Si machine_possible est faux, seul « deux joueurs » est proposé.
--   -- Annulation du dialogue = pas de rappel.
ButtonDialog = require "ui/widget/buttondialog"
UIManager = require "ui/uimanager"
import random from math

-- Trace de journal : sert aux parcours de fumée à vérifier qu'AUCUN dialogue
-- n'a été ouvert à l'ouverture d'une partie. pcall : absent en test pur.
dbg = (msg) ->
  ok, logger = pcall require, "logger"
  logger.dbg(msg) if ok and logger and logger.dbg

ouvrir = (opts) ->
  dbg "dialogue_partie : ouvrir"
  rappel = opts.rappel
  titre = opts.titre or "Nouvelle partie"
  machine_possible = opts.machine_possible != false
  config = {
    machine: false
    joueur: 1
    niveau: opts.niveau or 5
  }

  etape = nil
  fermer_etape = -> UIManager\close etape if etape

  terminer = ->
    fermer_etape!
    cfg = {machine: config.machine, joueur: config.joueur, niveau: config.niveau}
    rappel cfg if rappel

  boutons_niveau = ->
    lignes = {}
    for base = 1, 10, 5
      ligne = {}
      for k = base, math.min(base + 4, 10)
        ligne[#ligne + 1] = {
          text: tostring k
          callback: ->
            config.niveau = k
            terminer!
        }
      lignes[#lignes + 1] = ligne
    lignes

  demander_niveau = ->
    fermer_etape!
    etape = ButtonDialog\new {title: titre, modal: true, buttons: boutons_niveau!}
    UIManager\show etape

  demander_couleur = ->
    fermer_etape!
    lignes = {
      {
        {
          text: "Jouer les blancs"
          callback: ->
            config.joueur = 1
            demander_niveau!
        }
      }
      {
        {
          text: "Jouer les noirs"
          callback: ->
            config.joueur = 2
            demander_niveau!
        }
      }
      {
        {
          text: "Couleur au hasard"
          callback: ->
            config.joueur = random 1, 2
            demander_niveau!
        }
      }
    }
    etape = ButtonDialog\new {title: titre, modal: true, buttons: lignes}
    UIManager\show etape

  -- Étape 1 : adversaire.
  lignes1 = {}
  if machine_possible
    lignes1[#lignes1 + 1] = {
      {
        text: "Contre la machine"
        callback: ->
          config.machine = true
          demander_couleur!
      }
    }
  lignes1[#lignes1 + 1] = {
    {
      text: "Deux joueurs"
      callback: ->
        config.machine = false
        terminer!
    }
  }
  etape = ButtonDialog\new {title: titre, modal: true, buttons: lignes1}
  UIManager\show etape

:ouvrir