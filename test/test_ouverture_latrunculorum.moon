-- test/test_ouverture_latrunculorum.moon
-- Tests de l'ouverture et de la persistance du latrunculorum apres migration
-- sur bg_plateau :
--   * la sauvegarde moteur (latrunculorum_machine.sav, format exporter!) est
--     relue par le `def` et reecrite a l'identique ;
--   * la decision d'ouverture (reprendre / nouvelle humaine) de la base
--     fonctionne avec le `def` latrunculorum (meme fichier de partie) ;
--   * confirmation d'abandon avant « Nouvelle partie… » si un coup a ete joue ;
--   * niveau memorise servi au dialogue et resauvegarde a la validation.
--
-- Adaptation : l'ancien test pilotait les methodes maison `ouvrir!`/
-- `nouvelle_partie!` du module ; ces methodes ont disparu au profit de la base
-- (deja couverte par test_bg_plateau). On verifie ici les MEMES intentions
-- (reprise, nouvelle, confirmation, reglages) a travers le `def` et la base.
helpers = require "test.helpers"
faux = require "test.faux_koreader"
B = require "bg_ouverture"
Reglages = B.Reglages
Historique = require("bg_historique").Historique
Latrunculorum = require "ai_latrunculorum"
Ui = require "board_games_latrunculorum"
Plateau = Ui.Plateau
def = Ui.def

-- Reglages : stockage injecte (pas de LuaSettings en test pur).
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
DOSSIER = (require "datastorage")\getDataDir!
SAV = "#{DOSSIER}/latrunculorum_machine.sav"
CSAV = "#{DOSSIER}/latrunculorum_config.sav"

results = {}
push = (v) -> results[#results + 1] = v

-- Objet nu : la base sans init (I/O et dessin remplaces par des doubles).
plateau_nu = ->
  o = setmetatable {}, {__index: Plateau}
  o.def = def
  o.config = {delai: 0.3}
  o.historique = Historique.nouveau!
  o.partie_sav = SAV
  o.config_sav = CSAV
  o.machine_reflechit = false
  o

ecrire_sauvegarde = (j) ->
  f = io.open SAV, "w"
  f\write j\exporter!
  f\close!

-- --------------------------------------------------------------------------
-- Persistance du moteur (fichiers/formats d'avant la base).
-- --------------------------------------------------------------------------
push helpers.runTest "latrunculorum : sauver/charger_sauvegarde sur le fichier moteur", ->
  def.nouvelle_partie_humaine!
  def.tap 1, 1
  helpers.assertEqual def.coups_joues!, 1, "une pose jouée"
  def.sauver_sauvegarde!
  f = io.open SAV, "r"
  helpers.assertTrue f, "fichier latrunculorum_machine.sav écrit"
  entete = f\read!
  f\close!
  helpers.assertEqual entete, "LATRUN 1", "en-tête du format moteur"
  def.nouvelle_partie_humaine!
  helpers.assertEqual def.coups_joues!, 0, "partie réinitialisée"
  def.charger_sauvegarde!
  helpers.assertEqual def.coups_joues!, 1, "sauvegarde relue : une pose"
  helpers.assertFalse def.est_finie!, "partie non finie en phase 1"
  os.remove SAV

push helpers.runTest "latrunculorum : exporter/importer restauré à l'identique", ->
  def.nouvelle_partie_humaine!
  def.tap 3, 3
  s = def.exporter!
  def.nouvelle_partie_humaine!
  helpers.assertEqual def.coups_joues!, 0
  helpers.assertTrue def.importer(s), "import réussi"
  helpers.assertEqual def.coups_joues!, 1, "état restauré"

push helpers.runTest "latrunculorum : importer rejette une chaîne illisible", ->
  helpers.assertFalse def.importer("b x"), "import invalide -> faux"

push helpers.runTest "latrunculorum : config écrite au format multi-lignes historique", ->
  def.nouvelle_partie_humaine!
  o = plateau_nu!
  o.config = {machine: true, joueur: 2, niveau: 7, delai: 0.3}
  o\sauver_config!
  f = io.open CSAV, "r"
  contenu = f\read "*a"
  f\close!
  helpers.assertTrue contenu\find("machine 1", 1, true), "ligne machine"
  helpers.assertTrue contenu\find("joueur 2", 1, true), "ligne joueur"
  helpers.assertTrue contenu\find("niveau 7", 1, true), "ligne niveau"
  o2 = plateau_nu!
  o2\charger_config!
  helpers.assertEqual o2.config.machine, true, "relu"
  helpers.assertEqual o2.config.joueur, 2, "relu joueur"
  helpers.assertEqual o2.config.niveau, 7, "relu niveau"
  os.remove CSAV

-- --------------------------------------------------------------------------
-- Décision d'ouverture de la base avec le def latrunculorum.
-- --------------------------------------------------------------------------
push helpers.runTest "ouverture : sauvegarde non finie -> reprendre", ->
  j = Latrunculorum.nouveau!
  j\jouer {type: "placement", x: 1, y: 1}
  ecrire_sauvegarde j
  o = plateau_nu!
  o.config = {machine: true, joueur: 2, niveau: 9}
  o.appliquer_config = (cfg, reset) => @_recu = {cfg: cfg, reset: reset}
  o\demarrer_ouverture!
  helpers.assertEqual o._recu.reset, false, "plateau conservé (reprise)"
  helpers.assertTrue o._recu.cfg == o.config, "config de reprise conservée"
  os.remove SAV

push helpers.runTest "ouverture : aucune sauvegarde -> nouvelle humaine", ->
  os.remove SAV
  o = plateau_nu!
  o.config = {}
  o.appliquer_config = (cfg, reset) => @_recu = {cfg: cfg, reset: reset}
  o\demarrer_ouverture!
  helpers.assertEqual o._recu.reset, true, "plateau remis à zéro"
  helpers.assertEqual o._recu.cfg.machine, false, "deux joueurs par défaut"

-- --------------------------------------------------------------------------
-- Confirmation d'abandon avant « Nouvelle partie… ».
-- --------------------------------------------------------------------------
push helpers.runTest "Nouvelle partie… : confirmation modale si un coup est joué", ->
  def.nouvelle_partie_humaine!
  def.tap 1, 1
  o = plateau_nu!
  faux.UIManager.affichages = {}
  n = #faux.DialoguePartieCaptures.tous
  o\ouvrir_nouvelle_partie!
  d = faux.UIManager.affichages[#faux.UIManager.affichages]
  helpers.assertTrue d and d.modal, "ConfirmBox modale"
  helpers.assertEqual #faux.DialoguePartieCaptures.tous, n, "pas de dialogue avant confirmation"
  d.ok_callback!
  helpers.assertEqual #faux.DialoguePartieCaptures.tous, n + 1, "dialogue après confirmation"

push helpers.runTest "Nouvelle partie… : dialogue direct sans coup joué", ->
  def.nouvelle_partie_humaine!
  o = plateau_nu!
  n = #faux.DialoguePartieCaptures.tous
  o\ouvrir_nouvelle_partie!
  helpers.assertEqual #faux.DialoguePartieCaptures.tous, n + 1, "dialogue direct"

-- --------------------------------------------------------------------------
-- Reglages memorises.
-- --------------------------------------------------------------------------
push helpers.runTest "dialogue : niveau mémorisé servi et resauvegardé", ->
  store[Reglages.chemin "latrunculorum"] = {niveau: 6}
  def.nouvelle_partie_humaine!
  o = plateau_nu!
  recu = {}
  o.appliquer_config = (cfg, reset) => @_recu = {cfg: cfg, reset: reset}
  o\ouvrir_dialogue!
  opts = faux.DialoguePartieCaptures.dernier
  helpers.assertEqual opts.titre, "Latrunculorum", "titre du dialogue"
  helpers.assertTrue opts.machine_possible, "machine proposée"
  helpers.assertEqual opts.niveau, 6, "niveau 6 mémorisé passé au dialogue"
  opts.rappel {machine: true, joueur: 2, niveau: 8}
  helpers.assertEqual o._recu.cfg.niveau, 8, "config appliquée"
  r = Reglages.charger "latrunculorum"
  helpers.assertEqual r.niveau, 8, "niveau resauvegardé"
  store[Reglages.chemin "latrunculorum"] = nil

os.exit 1 if not helpers.report results
print "All tests passed"
