-- test/test_ui_ouverture.moon
-- Tests d'ouverture directe des jeux (sans dialogue) et du bouton
-- « Nouvelle partie ». Les moteurs et modules KOReader sont doublés via
-- test/faux_koreader ; la logique est celle de bg_ouverture.
helpers = require "test.helpers"
faux = require "test.faux_koreader"

-- --------------------------------------------------------------------------
-- Doubles : moteur othello, IA et adversaire.
-- --------------------------------------------------------------------------
moteur = {
  plateau: {}
  joueur: 1
  _fini: false
}
moteur.coup_possible = (self) -> nil, self._fini
moteur.commencer = -> true
moteur.sauver = -> true
moteur.charger = -> true
moteur.placer = (self) -> self.joueur
moteur.passer = (self) -> self.joueur
moteur.scores = -> {2, 2}
package.loaded["bg_othello"] = moteur
package.loaded["ai_othello"] = {depuis_plateau: -> {}}
package.loaded["adversaire"] = {nouveau: (o) -> {reflechir: (->), fermer: (->)}}

Othello = require("board_games_othello").Plateau
B = require "bg_ouverture"
Reglages = B.Reglages

-- Réglages injectés (pas de LuaSettings en test pur).
store = {}
Reglages.data_dir = "./tests/tmp"
Reglages.new_settings = (chemin) ->
  store[chemin] or= {}
  d = store[chemin]
  {
    readSetting: (_, cle) -> d[cle]
    saveSetting: (_, cle, v) -> d[cle] = v
    flush: -> true
    close: -> true
  }

os.execute "mkdir -p tests/tmp"
SAV = "./tests/tmp/othello.sav"

results = {}
push = (v) -> results[#results + 1] = v

construire_othello = (config) ->
  o = setmetatable {}, {__index: Othello}
  o.config = config or {machine: false, joueur: 1, niveau: 5}
  o.partie_sav = SAV
  o.config_sav = SAV\gsub "%.sav$", "_config.sav"
  o.appliquer_config = (cfg, reset) =>
    @_recu = {cfg: cfg, reset: reset}
  o

ecrire_sav = ->
  f = io.open SAV, "w"
  f\write "2\n"
  f\write ". . . . . . . .\n. . . . . . . .\n. . . . . . . .\n. . . 1 2 . . .\n. . . 2 1 . . .\n. . . . . . . .\n. . . . . . . .\n. . . . . . . .\n"
  f\close!

-- --------------------------------------------------------------------------
-- Othello
-- --------------------------------------------------------------------------

push helpers.runTest "othello : sans sauvegarde -> nouvelle humaine, sans dialogue", ->
  os.remove SAV
  n = #faux.UIManager.affichages
  moteur._fini = false
  Reglages.sauver "othello", {un_joueur: true}
  o = construire_othello {machine: true, joueur: 2, niveau: 7}
  o\demarrer_ouverture!
  helpers.assertEqual o._recu.reset, true, "plateau remis à zéro"
  helpers.assertEqual o._recu.cfg.machine, false
  helpers.assertEqual o._recu.cfg.joueur, 1
  helpers.assertEqual o._recu.cfg.niveau, 5
  helpers.assertEqual #faux.UIManager.affichages, n, "aucun dialogue ouvert"
  helpers.assertEqual Reglages.charger("othello").un_joueur, false, "« Un joueur » décoché et persisté"
  Reglages.sauver "othello", {un_joueur: false, couleur: "blancs"}

push helpers.runTest "othello : sauvegarde non finie -> reprendre la config, sans dialogue", ->
  ecrire_sav!
  n = #faux.UIManager.affichages
  moteur._fini = false
  o = construire_othello {machine: true, joueur: 2, niveau: 7}
  o\demarrer_ouverture!
  helpers.assertEqual o._recu.reset, false, "plateau conservé"
  helpers.assertTrue o._recu.cfg == o.config, "config de la sauvegarde reprise"
  helpers.assertEqual o._recu.cfg.machine, true
  helpers.assertEqual o._recu.cfg.joueur, 2
  helpers.assertEqual #faux.UIManager.affichages, n, "aucun dialogue ouvert"
  helpers.assertEqual Reglages.charger("othello").un_joueur, true, "réglages resynchronisés sur la partie"
  Reglages.sauver "othello", {un_joueur: false, couleur: "blancs"}

push helpers.runTest "othello : sauvegarde finie -> nouvelle humaine", ->
  ecrire_sav!
  moteur._fini = true
  Reglages.sauver "othello", {un_joueur: true}
  o = construire_othello {machine: true, joueur: 2, niveau: 7}
  o\demarrer_ouverture!
  helpers.assertEqual o._recu.reset, true
  helpers.assertEqual o._recu.cfg.machine, false
  helpers.assertEqual o._recu.cfg.joueur, 1
  helpers.assertEqual Reglages.charger("othello").un_joueur, false, "« Un joueur » décoché (partie finie)"
  Reglages.sauver "othello", {un_joueur: false, couleur: "blancs"}
  os.remove SAV

push helpers.runTest "othello : coups_joues compte les pions au-delà des 4 initiaux", ->
  o = setmetatable {}, {__index: Othello}
  o.coups_joues = Othello.coups_joues
  moteur.plateau = {{0,1,0},{1,1,1},{0,0,2},{0,0,0}}
  helpers.assertEqual o\coups_joues!, 1
  moteur.plateau = {}
  helpers.assertEqual o\coups_joues!, 0

push helpers.runTest "othello : bouton, partie en cours avec un coup -> ConfirmBox puis lancement direct", ->
  moteur._fini = false
  o = construire_othello!
  o.coups_joues = => 3
  o.config = {machine: false, joueur: 1, niveau: 5, delai: 0.3}
  o.demarrer_partie = (cfg) => @_cfg = cfg
  o\ouvrir_nouvelle_partie!
  d = faux.UIManager.affichages[#faux.UIManager.affichages]
  helpers.assertTrue d.modal, "ConfirmBox modale"
  helpers.assertEqual d.text, "Abandonner la partie en cours ?"
  helpers.assertEqual o._cfg, nil, "rien ne démarre avant confirmation"
  d.ok_callback!
  helpers.assertTrue o._cfg, "la partie démarre après confirmation"

push helpers.runTest "othello : bouton, aucun coup -> lancement direct", ->
  moteur._fini = false
  o = construire_othello!
  o.coups_joues = => 0
  o.config = {machine: false, joueur: 1, niveau: 5, delai: 0.3}
  faux.UIManager.affichages = {}
  o.demarrer_partie = (cfg) => @_cfg = cfg
  o\ouvrir_nouvelle_partie!
  helpers.assertTrue o._cfg, "la partie démarre sans confirmation"
  helpers.assertEqual #faux.UIManager.affichages, 0, "aucune fenêtre"

push helpers.runTest "othello : config_nouvelle_partie = réglages (machine, couleur, niveau)", ->
  store = {}
  Reglages.data_dir = "./tests/tmp"
  o = construire_othello!
  o.config = {machine: false, joueur: 1, niveau: 5, delai: 0.3}
  Reglages.sauver "othello", {un_joueur: true, couleur: "noirs", niveau: 3}
  cfg = o\config_nouvelle_partie!
  helpers.assertEqual cfg.machine, true, "contre la machine"
  helpers.assertEqual cfg.joueur, 2, "humain = noirs"
  helpers.assertEqual cfg.niveau, 3, "niveau mémorisé"
  Reglages.sauver "othello", {un_joueur: false, couleur: "blancs"}
  cfg = o\config_nouvelle_partie!
  helpers.assertEqual cfg.machine, false, "deux joueurs"
  helpers.assertEqual cfg.joueur, 1, "humain = blancs"
  -- « hasard » : camp tiré via math.random (remplacé ici).
  vrai_random = math.random
  math.random = -> 2
  Reglages.sauver "othello", {couleur: "hasard"}
  helpers.assertEqual o\config_nouvelle_partie!.joueur, 2, "hasard -> tirage"
  math.random = vrai_random

-- --------------------------------------------------------------------------
-- Dames / Checkers : le def alimente la base bg_plateau. La logique
-- d'ouverture elle-même (choisir / nouvelle humaine / reprise) est testée
-- dans test_bg_plateau ; ici on vérifie l'intégration du def des deux
-- variantes et ce qui est propre au jeu (coups_joues, est_finie, reprise).
-- --------------------------------------------------------------------------
package.loaded["ai_checkers"] = {depuis_jeu: -> {}}
Ck = require "board_games_checkers"
Dames = Ck.PlateauDames
Checkers8 = Ck.PlateauCheckers
DV = "./tests/tmp/dames.sav"
-- `exporter` du def dames (format de sauvegarde de la partie) : une partie
-- neuve non terminée, réutilisée pour écrire les sauvegardes de test.
exporter = Dames.def.exporter!

construire_checkers = (Plateau, config) ->
  c = setmetatable {}, {__index: Plateau}
  c.def = Plateau.def
  c.config = config or {machine: false, joueur: 1, niveau: 5}
  c.partie_sav = "./tests/tmp/#{c.def.nom}.sav"
  c.config_sav = "./tests/tmp/#{c.def.nom}_config.sav"
  c.appliquer_config = (cfg, reset) =>
    @_recu = {cfg: cfg, reset: reset}
  c

push helpers.runTest "dames : pas de sauvegarde -> nouvelle humaine, sans dialogue", ->
  os.remove DV
  Dames.def.nouvelle_partie_humaine!
  n = #faux.UIManager.affichages
  c = construire_checkers Dames, {machine: true, joueur: 2, niveau: 7}
  c\demarrer_ouverture!
  helpers.assertEqual c._recu.reset, true, "partie remise à neuf"
  helpers.assertEqual c._recu.cfg.machine, false
  helpers.assertEqual c._recu.cfg.joueur, 1
  helpers.assertEqual c._recu.cfg.niveau, 5
  helpers.assertEqual #faux.UIManager.affichages, n, "aucun dialogue ouvert"

push helpers.runTest "dames : sauvegarde non finie -> reprise (reset=false), sans dialogue", ->
  f = io.open DV, "w"
  f\write exporter
  f\close!
  n = #faux.UIManager.affichages
  c = construire_checkers Dames, {machine: true, joueur: 2, niveau: 7}
  c\demarrer_ouverture!
  helpers.assertEqual c._recu.reset, false, "partie conservée"
  helpers.assertTrue c._recu.cfg == c.config, "config reprise"
  helpers.assertEqual #faux.UIManager.affichages, n, "aucun dialogue ouvert"
  os.remove DV

push helpers.runTest "checkers (8×8) : sauvegarde non finie -> reprise aussi", ->
  f = io.open "./tests/tmp/checkers.sav", "w"
  f\write exporter
  f\close!
  c = construire_checkers Checkers8, {machine: false, joueur: 1, niveau: 5}
  c\demarrer_ouverture!
  helpers.assertEqual c._recu.reset, false, "partie conservée"
  os.remove "./tests/tmp/checkers.sav"

push helpers.runTest "dames : nouvelle_partie_humaine + est_finie faux sur une partie neuve", ->
  Dames.def.nouvelle_partie_humaine!
  helpers.assertFalse Dames.def.est_finie!, "partie neuve non finie"

push helpers.runTest "dames : coups_joues 0 au départ, 1 après un coup", ->
  Dames.def.nouvelle_partie_humaine!
  helpers.assertEqual Dames.def.coups_joues!, 0
  helpers.assertFalse Dames.def.tap(2, 7), "sélection : pas de coup"
  helpers.assertTrue Dames.def.tap(1, 6), "déplacement : coup joué"
  helpers.assertEqual Dames.def.coups_joues!, 1

push helpers.runTest "checkers (8×8) : coups_joues 0 au départ, 1 après un coup", ->
  Checkers8.def.nouvelle_partie_humaine!
  helpers.assertEqual Checkers8.def.coups_joues!, 0
  helpers.assertFalse Checkers8.def.tap(1, 6), "sélection"
  helpers.assertTrue Checkers8.def.tap(2, 5), "déplacement"
  helpers.assertEqual Checkers8.def.coups_joues!, 1

push helpers.runTest "dames : export puis import préserve l'état (aller-retour)", ->
  Dames.def.nouvelle_partie_humaine!
  Dames.def.tap 2, 7
  Dames.def.tap 1, 6
  coups = Dames.def.coups_joues!
  helpers.assertEqual coups, 1
  etat = Dames.def.exporter!
  Dames.def.importer etat
  helpers.assertEqual Dames.def.coups_joues!, coups, "état préservé par import"

push helpers.runTest "dames : l'ancien checkers_game.sav n'est plus migré", ->
  os.remove "./tests/tmp/dames.sav"
  os.remove "./tests/tmp/checkers_game.sav"
  Dames.def.nouvelle_partie_humaine!
  f = io.open "./tests/tmp/checkers_game.sav", "w"
  f\write "10\n"
  for y = 1, 10
    f\write ("0")\rep 10 .. "\n"
  f\write "1\n\n0\n1\n"
  f\close!
  helpers.assertTrue Dames.def.charger_sauvegarde!, "chargement sans erreur"
  helpers.assertFalse io.open("./tests/tmp/dames.sav", "r"),
    "checkers_game.sav ignoré : aucun dames.sav créé"
  helpers.assertEqual Dames.def.coups_joues!, 0, "partie neuve"
  helpers.assertFalse Dames.def.est_finie!, "partie neuve non finie"
  helpers.assertEqual #Dames.def.coups!, 0, "journal vide"
  os.remove "./tests/tmp/checkers_game.sav"
  os.remove "./tests/tmp/dames.sav"

os.exit 1 if not helpers.report results
print "All tests passed"
