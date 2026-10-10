-- test/test_ui_ouverture.moon
-- Tests d'ouverture directe des jeux (sans dialogue) et du bouton
-- « Nouvelle partie… ». Les moteurs et modules KOReader sont doublés via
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
package.loaded["othello"] = moteur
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
  n = #faux.DialoguePartieCaptures.tous
  moteur._fini = false
  o = construire_othello {machine: true, joueur: 2, niveau: 7}
  o\demarrer_ouverture!
  helpers.assertEqual o._recu.reset, true, "plateau remis à zéro"
  helpers.assertEqual o._recu.cfg.machine, false
  helpers.assertEqual o._recu.cfg.joueur, 1
  helpers.assertEqual o._recu.cfg.niveau, 5
  helpers.assertEqual #faux.DialoguePartieCaptures.tous, n, "aucun dialogue ouvert"

push helpers.runTest "othello : sauvegarde non finie -> reprendre la config, sans dialogue", ->
  ecrire_sav!
  n = #faux.DialoguePartieCaptures.tous
  moteur._fini = false
  o = construire_othello {machine: true, joueur: 2, niveau: 7}
  o\demarrer_ouverture!
  helpers.assertEqual o._recu.reset, false, "plateau conservé"
  helpers.assertTrue o._recu.cfg == o.config, "config de la sauvegarde reprise"
  helpers.assertEqual o._recu.cfg.machine, true
  helpers.assertEqual o._recu.cfg.joueur, 2
  helpers.assertEqual #faux.DialoguePartieCaptures.tous, n, "aucun dialogue ouvert"

push helpers.runTest "othello : sauvegarde finie -> nouvelle humaine", ->
  ecrire_sav!
  moteur._fini = true
  o = construire_othello {machine: true, joueur: 2, niveau: 7}
  o\demarrer_ouverture!
  helpers.assertEqual o._recu.reset, true
  helpers.assertEqual o._recu.cfg.machine, false
  helpers.assertEqual o._recu.cfg.joueur, 1
  os.remove SAV

push helpers.runTest "othello : coups_joues compte les pions au-delà des 4 initiaux", ->
  o = setmetatable {}, {__index: Othello}
  o.coups_joues = Othello.coups_joues
  moteur.plateau = {{0,1,0},{1,1,1},{0,0,2},{0,0,0}}
  helpers.assertEqual o\coups_joues!, 1
  moteur.plateau = {}
  helpers.assertEqual o\coups_joues!, 0

push helpers.runTest "othello : bouton, partie en cours avec un coup -> ConfirmBox modale puis dialogue", ->
  moteur._fini = false
  o = construire_othello!
  o.coups_joues = => 3
  o.ouvrir_dialogue = => @_dlg = true
  o\ouvrir_nouvelle_partie!
  d = faux.UIManager.affichages[#faux.UIManager.affichages]
  helpers.assertTrue d.modal, "ConfirmBox modale"
  helpers.assertFalse o._dlg, "le dialogue n'est pas ouvert avant confirmation"
  d.ok_callback!
  helpers.assertTrue o._dlg, "le dialogue s'ouvre après confirmation"

push helpers.runTest "othello : bouton, aucun coup -> dialogue direct", ->
  moteur._fini = false
  o = construire_othello!
  o.coups_joues = => 0
  o.ouvrir_dialogue = => @_dlg = true
  o\ouvrir_nouvelle_partie!
  helpers.assertTrue o._dlg, "le dialogue s'ouvre sans confirmation"

push helpers.runTest "othello : ouvrir_dialogue défauts mémorisés + rappel ->", ->
  store = {}
  Reglages.data_dir = "./tests/tmp"
  Reglages.sauver "othello", {niveau: 8, joueur: 2}
  n = #faux.DialoguePartieCaptures.tous
  o = construire_othello!
  o.demarrer_partie = (cfg) => @_cfg = cfg
  o\ouvrir_dialogue!
  opts = faux.DialoguePartieCaptures.dernier
  helpers.assertEqual #faux.DialoguePartieCaptures.tous, n + 1, "dialogue ouvert"
  helpers.assertEqual opts.niveau, 8, "niveau mémorisé proposé"
  helpers.assertTrue opts.rappel, "rappel fourni"
  opts.rappel {machine: true, joueur: 2, niveau: 8}
  helpers.assertEqual o._cfg.niveau, 8, "rappel -> transmis"

os.exit 1 if not helpers.report results
print "All tests passed"
